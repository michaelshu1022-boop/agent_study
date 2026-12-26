from __future__ import annotations

from collections import Counter
from dataclasses import dataclass, field
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote

from analyzers_css_a11y import (
    BANNED_FONT_RE,
    EXTERNAL_URL_PREFIX_RE,
    PURE_BLACK_HEX_RE,
    CssAntiSlopReport,
    has_dom_aria_live,
    has_dom_interactive_aria,
    has_nonempty_focus_visible_rule,
    has_nonempty_reduced_motion_rule,
    has_opaque_pure_black,
    parse_css_declarations,
    scan_css_antislop,
)
from analyzers_js_svg import validate_js_blocks_node_check, validate_svg_board_with_patterns
from models import SuiteCollector, read_utf8_strict

HTML_VOID_TAGS = frozenset({
    "area", "base", "br", "col", "embed", "hr", "img", "input",
    "link", "meta", "param", "source", "track", "wbr",
})
RESOURCE_URL_ATTRS: dict[str, tuple[str, ...]] = {
    "script": ("src",),
    "link": ("href",),
    "img": ("src",),
    "iframe": ("src",),
    "source": ("src",),
    "video": ("src", "poster"),
    "audio": ("src",),
    "track": ("src",),
    "object": ("data",),
    "embed": ("src",),
    "form": ("action",),
    "base": ("href",),
    "image": ("href", "xlink:href"),
    "use": ("href", "xlink:href"),
}
PRESENTATION_COLOR_ATTRS = (
    "fill", "stroke", "stop-color", "flood-color", "lighting-color", "bgcolor", "color",
)
PRESENTATION_FONT_ATTRS = ("font-family", "face")


@dataclass
class DomElement:
    tag: str
    attrs: dict[str, str]
    line: int


@dataclass
class InlineSvgSummary:
    line: int
    attrs: dict[str, str]
    child_tags: list[str] = field(default_factory=list)
    closed: bool = False


@dataclass
class ParsedHtmlDoc:
    path: Path
    raw_text: str
    tag_counts: Counter[str]
    elements: list[DomElement]
    style_blocks: list[tuple[int, str]]
    inline_styles: list[tuple[int, str, str]]
    script_blocks: list[tuple[int, dict[str, str], str]]
    inline_svgs: list[InlineSvgSummary]
    visible_text: str
    non_semantic_click_hits: list[str]
    external_resource_hits: list[str]
    local_links: list[tuple[int, str, str, str]]
    unclosed_svg_count: int


class MockupDomAnalyzer(HTMLParser):
    """Pure-stdlib HTML5 DOM analyzer separating active DOM, CSS, JS, SVG, and prose."""

    def __init__(self, path: Path) -> None:
        super().__init__(convert_charrefs=True)
        self.path = path
        self.tag_counts: Counter[str] = Counter()
        self.elements: list[DomElement] = []
        self.style_blocks: list[tuple[int, str]] = []
        self.inline_styles: list[tuple[int, str, str]] = []
        self.script_blocks: list[tuple[int, dict[str, str], str]] = []
        self.inline_svgs: list[InlineSvgSummary] = []
        self.visible_chunks: list[str] = []
        self.non_semantic_click_hits: list[str] = []
        self.external_resource_hits: list[str] = []
        self.local_links: list[tuple[int, str, str, str]] = []

        self._raw_mode: str | None = None
        self._raw_line: int = 1
        self._raw_attrs: dict[str, str] = {}
        self._raw_buf: list[str] = []
        self._svg_depth: int = 0
        self._current_svg: InlineSvgSummary | None = None

    def _record_resource_url(self, line: int, tag: str, attr_name: str, val: str) -> None:
        if not val:
            return
        if EXTERNAL_URL_PREFIX_RE.match(val):
            self.external_resource_hits.append(
                f"{self.path.name}:{line} <{tag} {attr_name}={val!r}>"
            )
        elif not val.startswith(("#", "data:", "mailto:", "javascript:", "about:", "tel:")):
            self.local_links.append((line, tag, attr_name, val))

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        t = tag.lower()
        line = self.getpos()[0]
        attr_map = {k.lower(): (v if v is not None else "") for k, v in attrs}
        self.tag_counts[t] += 1
        self.elements.append(DomElement(tag=t, attrs=attr_map, line=line))

        if "style" in attr_map and attr_map["style"].strip():
            self.inline_styles.append((line, t, attr_map["style"]))
        if t in ("div", "span") and "onclick" in attr_map:
            self.non_semantic_click_hits.append(f"{self.path.name}:{line} <{t} onclick=...>")

        for attr_name in RESOURCE_URL_ATTRS.get(t, ()):
            self._record_resource_url(line, t, attr_name, attr_map.get(attr_name, "").strip())

        raw_srcset = attr_map.get("srcset", "").strip()
        if raw_srcset:
            for item in raw_srcset.split(","):
                cand = item.strip()
                if not cand or cand.startswith(("data:", "<")):
                    continue
                url_tok = cand.split()[0].strip()
                self._record_resource_url(line, t, "srcset", url_tok)

        if t == "a":
            href = attr_map.get("href", "").strip()
            if href and not EXTERNAL_URL_PREFIX_RE.match(href) and not href.startswith(
                ("#", "data:", "mailto:", "javascript:", "tel:")
            ):
                self.local_links.append((line, "a", "href", href))

        if t == "svg":
            if self._svg_depth == 0:
                self._current_svg = InlineSvgSummary(line=line, attrs=attr_map)
            self._svg_depth += 1
        elif self._svg_depth > 0 and self._current_svg is not None:
            self._current_svg.child_tags.append(t)

        if t in ("script", "style"):
            self._raw_mode = t
            self._raw_line = line
            self._raw_attrs = attr_map
            self._raw_buf = []

    def handle_startendtag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        t = tag.lower()
        self.handle_starttag(t, attrs)
        if t not in HTML_VOID_TAGS:
            self.handle_endtag(t)

    def handle_endtag(self, tag: str) -> None:
        t = tag.lower()
        if self._raw_mode == t:
            content = "".join(self._raw_buf)
            if t == "style":
                self.style_blocks.append((self._raw_line, content))
            elif t == "script":
                self.script_blocks.append((self._raw_line, self._raw_attrs, content))
            self._raw_mode = None
            self._raw_buf = []

        if t == "svg" and self._svg_depth > 0:
            self._svg_depth -= 1
            if self._svg_depth == 0 and self._current_svg is not None:
                self._current_svg.closed = True
                self.inline_svgs.append(self._current_svg)
                self._current_svg = None

    def handle_data(self, data: str) -> None:
        if self._raw_mode is not None:
            self._raw_buf.append(data)
        else:
            self.visible_chunks.append(data)


def analyze_html_file(path: Path) -> tuple[ParsedHtmlDoc | None, str | None]:
    raw_text, err = read_utf8_strict(path)
    if raw_text is None:
        return None, err
    parser = MockupDomAnalyzer(path)
    try:
        parser.feed(raw_text)
        parser.close()
    except Exception as exc:
        return None, f"HTML parse error in {path}: {exc}"
    return (
        ParsedHtmlDoc(
            path=path,
            raw_text=raw_text,
            tag_counts=parser.tag_counts,
            elements=parser.elements,
            style_blocks=parser.style_blocks,
            inline_styles=parser.inline_styles,
            script_blocks=parser.script_blocks,
            inline_svgs=parser.inline_svgs,
            visible_text=" ".join(parser.visible_chunks),
            non_semantic_click_hits=parser.non_semantic_click_hits,
            external_resource_hits=parser.external_resource_hits,
            local_links=parser.local_links,
            unclosed_svg_count=parser._svg_depth,
        ),
        None,
    )


def _iter_linked_local_css(
    doc: ParsedHtmlDoc, workspace_root: Path | None = None
) -> list[tuple[str, str | None, str | None]]:
    found: list[tuple[str, str | None, str | None]] = []
    seen: set[Path] = set()
    bound_root: Path | None = None
    if workspace_root is not None:
        try:
            bound_root = workspace_root.resolve()
        except OSError:
            bound_root = workspace_root
    for _, tag, attr, raw_target in doc.local_links:
        if tag == "link" and attr == "href":
            clean_rel = unquote(raw_target.split("#", 1)[0].split("?", 1)[0]).strip()
            if clean_rel.lower().endswith(".css"):
                try:
                    target_path = (doc.path.parent / clean_rel).resolve()
                    if bound_root is not None and not target_path.is_relative_to(bound_root):
                        continue
                    if target_path in seen or not target_path.is_file():
                        continue
                except OSError:
                    continue
                seen.add(target_path)
                txt, err = read_utf8_strict(target_path)
                if txt is not None:
                    found.append((target_path.name, txt, None))
                else:
                    found.append((target_path.name, None, f"{doc.path.name}->{target_path.name}: {err or 'unreadable CSS'}"))
    return found


def scan_html_css_antislop(
    doc: ParsedHtmlDoc, workspace_root: Path | None = None, include_tokens_css: bool = False
) -> CssAntiSlopReport:
    pb: list[str] = []
    bf: list[str] = []
    pg: list[str] = []
    eu: list[str] = []
    re_errs: list[str] = []

    for css_name, css_txt, css_err in _iter_linked_local_css(doc, workspace_root):
        if css_err is not None or css_txt is None:
            re_errs.append(css_err or f"{doc.path.name}->{css_name}: unreadable CSS")
            continue
        if css_name == "tokens.css" and not include_tokens_css:
            continue
        rep = scan_css_antislop(f"{doc.path.name}->{css_name}", css_txt)
        pb.extend(rep.pure_black_hits)
        bf.extend(rep.banned_font_hits)
        pg.extend(rep.purple_gradient_hits)
        eu.extend(rep.external_css_url_hits)

    for line, block in doc.style_blocks:
        rep = scan_css_antislop(f"{doc.path.name}:<style@{line}>", block)
        pb.extend(rep.pure_black_hits)
        bf.extend(rep.banned_font_hits)
        pg.extend(rep.purple_gradient_hits)
        eu.extend(rep.external_css_url_hits)

    for line, tag, inline_st in doc.inline_styles:
        rep = scan_css_antislop(f"{doc.path.name}:<{tag}@L{line}>", inline_st)
        pb.extend(rep.pure_black_hits)
        bf.extend(rep.banned_font_hits)
        pg.extend(rep.purple_gradient_hits)
        eu.extend(rep.external_css_url_hits)

    for el in doc.elements:
        for attr_k in PRESENTATION_COLOR_ATTRS:
            val = el.attrs.get(attr_k, "").strip()
            if val and has_opaque_pure_black(val):
                pb.append(f"{doc.path.name}:<{el.tag}@L{el.line} {attr_k}={val!r}>")
        for attr_k in PRESENTATION_FONT_ATTRS:
            val = el.attrs.get(attr_k, "").strip()
            if val and BANNED_FONT_RE.search(val):
                bf.append(f"{doc.path.name}:<{el.tag}@L{el.line} {attr_k}={val!r}>")

    return CssAntiSlopReport(pb, bf, pg, eu, re_errs)


def effective_css_for_html(doc: ParsedHtmlDoc, workspace_root: Path) -> str:
    """Return comment-stripped combined CSS across linked local stylesheets and <style> blocks."""
    chunks: list[str] = []
    for _, css_txt, _ in _iter_linked_local_css(doc, workspace_root):
        if css_txt is not None:
            stripped, _ = parse_css_declarations(css_txt)
            chunks.append(stripped)
    for _, css_block in doc.style_blocks:
        stripped, _ = parse_css_declarations(css_block)
        chunks.append(stripped)
    return "\n".join(chunks)


def validate_svg_board(
    collector: SuiteCollector, svg_path: Path
) -> tuple[bool, str, dict[str, object]]:
    return validate_svg_board_with_patterns(
        collector,
        svg_path,
        EXTERNAL_URL_PREFIX_RE,
        has_opaque_pure_black,
        BANNED_FONT_RE,
        scan_css_antislop,
    )


__all__ = [
    "BANNED_FONT_RE",
    "EXTERNAL_URL_PREFIX_RE",
    "PURE_BLACK_HEX_RE",
    "CssAntiSlopReport",
    "DomElement",
    "InlineSvgSummary",
    "MockupDomAnalyzer",
    "ParsedHtmlDoc",
    "analyze_html_file",
    "effective_css_for_html",
    "has_dom_aria_live",
    "has_dom_interactive_aria",
    "has_nonempty_focus_visible_rule",
    "has_nonempty_reduced_motion_rule",
    "has_opaque_pure_black",
    "parse_css_declarations",
    "scan_css_antislop",
    "scan_html_css_antislop",
    "validate_js_blocks_node_check",
    "validate_svg_board",
]
