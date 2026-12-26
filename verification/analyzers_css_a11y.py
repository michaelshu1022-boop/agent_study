from __future__ import annotations

import colorsys
from dataclasses import dataclass, field
import re

EXTERNAL_URL_PREFIX_RE = re.compile(r"^(?:https?:|//)", re.IGNORECASE)
PURE_BLACK_HEX_RE = re.compile(
    r"(?<![0-9A-Fa-f])#(?:000000(?:[fF]{2})?|000(?:[fF])?)(?![0-9A-Fa-f])"
)
PURE_BLACK_KEYWORD_RE = re.compile(
    r"(?<![a-zA-Z0-9_$-])black(?![a-zA-Z0-9_-])", re.IGNORECASE
)
RGBA_CALL_RE = re.compile(r"\brgba?\(\s*([^()]*)\)", re.IGNORECASE)
HSLA_CALL_RE = re.compile(r"\bhsla?\(\s*([^()]*)\)", re.IGNORECASE)
QUOTED_STR_RE = re.compile(r"""(?:"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')""")
BANNED_FONT_RE = re.compile(r"(?<!-)\b(?:Inter|Roboto)\b(?!-)", re.IGNORECASE)
GRADIENT_CALL_RE = re.compile(
    r"(?:linear|radial|conic)-gradient\s*\((?:[^()]*|\([^()]*\))*\)",
    re.IGNORECASE,
)
NAMED_PURPLE_RE = re.compile(
    r"\b(?:purple|violet|indigo|fuchsia|magenta|blueviolet|darkviolet)\b",
    re.IGNORECASE,
)
HEX_STOP_RE = re.compile(r"#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{3})\b")
CSS_IMPORT_EXT_RE = re.compile(
    r"@import\s+(?:url\(\s*)?['\"]?(https?:|//)", re.IGNORECASE
)
CSS_URL_FUNC_RE = re.compile(r"url\(\s*(['\"]?)(.*?)\1\s*\)", re.IGNORECASE)


def _is_zero_channel(tok: str) -> bool:
    s = tok.strip().lower()
    for suf in ("deg", "rad", "grad", "turn", "%"):
        if s.endswith(suf):
            s = s[: -len(suf)].strip()
            break
    try:
        return abs(float(s)) < 1e-9
    except ValueError:
        return False


def _is_opaque_alpha(tok: str) -> bool:
    s = tok.strip().lower()
    try:
        if s.endswith("%"):
            return float(s[:-1].strip()) >= 99.9
        return float(s) >= 0.999
    except ValueError:
        return False


def _split_color_args(inner: str) -> tuple[list[str], str | None]:
    if "/" in inner:
        left, alpha_raw = inner.split("/", 1)
        chans = [p for p in re.split(r"[\s,]+", left.strip()) if p]
        return chans, alpha_raw.strip()
    if "," in inner:
        parts = [p.strip() for p in inner.split(",") if p.strip()]
    else:
        parts = [p for p in inner.strip().split() if p]
    if len(parts) >= 4:
        return parts[:3], parts[3]
    return parts, None


def has_opaque_pure_black(val: str) -> bool:
    """Detect opaque pure black (#000/#000000/#000f/#000000ff, rgb/rgba=1, hsl/hsla L=0%, black)."""
    if not val:
        return False
    if PURE_BLACK_HEX_RE.search(val):
        return True
    for m in RGBA_CALL_RE.finditer(val):
        chans, alpha = _split_color_args(m.group(1))
        if len(chans) == 3 and all(_is_zero_channel(c) for c in chans):
            if alpha is None or _is_opaque_alpha(alpha):
                return True
    for m in HSLA_CALL_RE.finditer(val):
        chans, alpha = _split_color_args(m.group(1))
        if len(chans) == 3 and _is_zero_channel(chans[2]):
            if alpha is None or _is_opaque_alpha(alpha):
                return True
    unquoted = QUOTED_STR_RE.sub(" ", val)
    if PURE_BLACK_KEYWORD_RE.search(unquoted):
        return True
    return False


def parse_css_declarations(css: str) -> tuple[str, list[tuple[str, str]]]:
    """Quote- & comment-aware CSS lexer preventing false positives in comments/selectors/data URIs."""
    n = len(css)
    i = 0
    clean: list[str] = []
    while i < n:
        ch = css[i]
        if ch in ('"', "'"):
            q = ch
            clean.append(ch)
            i += 1
            while i < n:
                c2 = css[i]
                clean.append(c2)
                if c2 == "\\" and i + 1 < n:
                    i += 1
                    clean.append(css[i])
                elif c2 == q:
                    i += 1
                    break
                i += 1
        elif ch == "/" and i + 1 < n and css[i + 1] == "*":
            end = css.find("*/", i + 2)
            i = n if end == -1 else end + 2
            clean.append(" ")
        else:
            clean.append(ch)
            i += 1
    stripped = "".join(clean)

    decls: list[tuple[str, str]] = []
    buf: list[str] = []
    paren_depth = 0
    i = 0
    m = len(stripped)
    while i < m:
        ch = stripped[i]
        if ch in ('"', "'"):
            q = ch
            buf.append(ch)
            i += 1
            while i < m:
                c2 = stripped[i]
                buf.append(c2)
                if c2 == "\\" and i + 1 < m:
                    i += 1
                    buf.append(stripped[i])
                elif c2 == q:
                    i += 1
                    break
                i += 1
            continue
        if ch == "(":
            paren_depth += 1
            buf.append(ch)
        elif ch == ")":
            paren_depth = max(0, paren_depth - 1)
            buf.append(ch)
        elif paren_depth == 0 and ch == "{":
            buf.clear()
        elif paren_depth == 0 and ch in (";", "}"):
            stmt = "".join(buf).strip()
            buf.clear()
            if stmt and not stmt.startswith("@") and ":" in stmt:
                prop, val = stmt.split(":", 1)
                decls.append((prop.strip().lower(), val.strip()))
        else:
            buf.append(ch)
        i += 1
    tail = "".join(buf).strip()
    if tail and not tail.startswith("@") and ":" in tail:
        prop, val = tail.split(":", 1)
        decls.append((prop.strip().lower(), val.strip()))
    return stripped, decls


@dataclass
class CssAntiSlopReport:
    pure_black_hits: list[str]
    banned_font_hits: list[str]
    purple_gradient_hits: list[str]
    external_css_url_hits: list[str]
    read_error_hits: list[str] = field(default_factory=list)


def scan_css_antislop(source_label: str, css_raw: str) -> CssAntiSlopReport:
    stripped, decls = parse_css_declarations(css_raw)
    pure_black: list[str] = []
    banned_font: list[str] = []
    purple_grad: list[str] = []
    ext_urls: list[str] = []

    for m in CSS_IMPORT_EXT_RE.finditer(stripped):
        ext_urls.append(f"{source_label}: @import {m.group(0)}")

    for prop, val in decls:
        if prop == "content":
            continue
        is_font_prop = prop in ("font-family", "font") or "font" in prop
        if not is_font_prop and has_opaque_pure_black(val):
            pure_black.append(f"{source_label}: {prop}: {val}")
        if is_font_prop and BANNED_FONT_RE.search(val):
            banned_font.append(f"{source_label}: {prop}: {val}")
        for um in CSS_URL_FUNC_RE.finditer(val):
            target = um.group(2).strip()
            if EXTERNAL_URL_PREFIX_RE.match(target):
                ext_urls.append(f"{source_label}: {prop} url({target})")

    for gm in GRADIENT_CALL_RE.finditer(stripped):
        gtxt = gm.group(0)
        if NAMED_PURPLE_RE.search(gtxt):
            purple_grad.append(f"{source_label}: {gtxt[:80]}")
            continue
        for hm in HEX_STOP_RE.finditer(gtxt):
            hx = hm.group(1)
            if len(hx) == 3:
                hx = "".join(c * 2 for c in hx)
            r, g, b = int(hx[0:2], 16) / 255.0, int(hx[2:4], 16) / 255.0, int(hx[4:6], 16) / 255.0
            h, l, s = colorsys.rgb_to_hls(r, g, b)
            if 245.0 <= (h * 360.0) <= 315.0 and s > 0.55 and 0.12 < l < 0.88:
                purple_grad.append(f"{source_label}: {gtxt[:80]}")
                break

    return CssAntiSlopReport(pure_black, banned_font, purple_grad, ext_urls)


def has_nonempty_focus_visible_rule(clean_css: str) -> bool:
    """Verify at least one non-empty :focus-visible CSS declaration block exists."""
    for m in re.finditer(r":focus-visible[^{]*\{([^}]*)\}", clean_css, re.I | re.S):
        if ":" in m.group(1) and m.group(1).strip():
            return True
    return False


def has_nonempty_reduced_motion_rule(clean_css: str) -> bool:
    """Verify @media (prefers-reduced-motion: reduce) exists with a non-empty inner rule block."""
    for m in re.finditer(r"@media[^{]*prefers-reduced-motion\s*:\s*reduce[^{]*\{", clean_css, re.I):
        depth = 1
        idx = m.end()
        inner: list[str] = []
        while idx < len(clean_css) and depth > 0:
            ch = clean_css[idx]
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    break
            inner.append(ch)
            idx += 1
        body = "".join(inner)
        if ":" in body and re.search(r"\{\s*[^}\s][^}]*\}", body, re.S):
            return True
    return False


def has_dom_aria_live(doc: object) -> bool:
    """Check parsed DOM elements (not HTML comments/prose) for aria-live or status/alert role."""
    elements = getattr(doc, "elements", ())
    for el in elements:
        attrs: dict[str, str] = getattr(el, "attrs", {})
        live = attrs.get("aria-live", "").strip().lower()
        role = attrs.get("role", "").strip().lower()
        if live in ("polite", "assertive") or role in ("status", "alert"):
            return True
    return False


def has_dom_interactive_aria(doc: object) -> bool:
    """Check parsed DOM elements for <details> or interactive ARIA state attributes."""
    tag_counts = getattr(doc, "tag_counts", {})
    if tag_counts.get("details", 0) >= 1:
        return True
    aria_keys = ("aria-expanded", "aria-pressed", "aria-selected", "aria-checked", "aria-controls")
    elements = getattr(doc, "elements", ())
    return any(any(k in getattr(el, "attrs", {}) for k in aria_keys) for el in elements)
