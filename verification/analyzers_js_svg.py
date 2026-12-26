from __future__ import annotations

from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from typing import Callable
from urllib.parse import unquote
import xml.etree.ElementTree as ET

from models import SuiteCollector, read_utf8_strict

_NODE_SYNTAX_CACHE: dict[tuple[str, bool], tuple[bool, str]] = {}
_SVG_COLOR_ATTRS = (
    "fill", "stroke", "stop-color", "flood-color", "lighting-color", "bgcolor", "color",
)
_SVG_FONT_ATTRS = ("font-family", "face")


def validate_js_blocks_node_check(
    collector: SuiteCollector,
    doc: object,
) -> tuple[bool, str]:
    """Validate all inline & local external JS blocks for doc via node --check in PID-scoped temp dir."""
    path: Path = getattr(doc, "path")
    script_blocks: list[tuple[int, dict[str, str], str]] = getattr(doc, "script_blocks")
    local_links: list[tuple[int, str, str, str]] = getattr(doc, "local_links")

    cache_key = f"node_check::{path}"
    if cache_key in collector.cache:
        return collector.cache[cache_key]

    node_bin = shutil.which("node")
    if not node_bin:
        res = (False, "node binary not found on PATH for JS syntax check")
        collector.cache[cache_key] = res
        return res

    js_units: list[tuple[str, str, bool]] = []
    for line, attrs, code in script_blocks:
        stype = attrs.get("type", "").strip().lower()
        if stype in ("application/json", "application/ld+json", "importmap"):
            try:
                json.loads(code)
            except json.JSONDecodeError as exc:
                res = (False, f"{path.name}:{line} invalid JSON script block: {exc}")
                collector.cache[cache_key] = res
                return res
            continue
        if attrs.get("src"):
            continue
        if code.strip():
            js_units.append((f"{path.name}:L{line}", code, stype == "module"))

    for line, tag, attr, raw_target in local_links:
        if tag == "script" and attr == "src":
            clean_rel = unquote(raw_target.split("#", 1)[0].split("?", 1)[0])
            try:
                script_path = (path.parent / clean_rel).resolve()
                is_file = script_path.is_file()
            except OSError as exc:
                res = (False, f"{path.name}:L{line} OS error accessing script {raw_target}: {exc}")
                collector.cache[cache_key] = res
                return res
            if not is_file:
                res = (False, f"{path.name}:L{line} missing local script {raw_target}")
                collector.cache[cache_key] = res
                return res
            stxt, serr = read_utf8_strict(script_path)
            if stxt is None:
                res = (False, serr or "Invalid script encoding")
                collector.cache[cache_key] = res
                return res
            js_units.append((script_path.name, stxt, clean_rel.endswith(".mjs")))

    if not js_units:
        res = (False, f"{path.name} contains zero executable JS blocks")
        collector.cache[cache_key] = res
        return res

    unchecked: list[tuple[int, str, str, bool, tuple[str, bool]]] = []
    for idx, (label, code, is_mod) in enumerate(js_units):
        sig = (hashlib.sha256(code.encode("utf-8")).hexdigest(), is_mod)
        cached_unit = _NODE_SYNTAX_CACHE.get(sig)
        if cached_unit is not None:
            if not cached_unit[0]:
                res = (False, f"{label} failed node --check: {cached_unit[1]}")
                collector.cache[cache_key] = res
                return res
        else:
            unchecked.append((idx, label, code, is_mod, sig))

    if unchecked:
        prefix = f"agent_study_js_check_{os.getpid()}_"
        with tempfile.TemporaryDirectory(prefix=prefix) as tmp_dir:
            for idx, label, code, is_mod, sig in unchecked:
                ext = ".mjs" if is_mod else ".js"
                probe = Path(tmp_dir) / f"script_{idx}{ext}"
                probe.write_text(code, encoding="utf-8")
                proc = subprocess.run(
                    [node_bin, "--check", str(probe)],
                    capture_output=True,
                    text=True,
                    timeout=10,
                    check=False,
                )
                if proc.returncode != 0:
                    raw_err = (proc.stderr or proc.stdout).strip()
                    first_line = raw_err.splitlines()[0] if raw_err else "JS syntax error"
                    _NODE_SYNTAX_CACHE[sig] = (False, first_line)
                    res = (False, f"{label} failed node --check: {first_line}")
                    collector.cache[cache_key] = res
                    return res
                _NODE_SYNTAX_CACHE[sig] = (True, "ok")

    res = (True, f"{len(js_units)} JS script block(s) passed node --check")
    collector.cache[cache_key] = res
    return res


def validate_svg_board_with_patterns(
    collector: SuiteCollector,
    svg_path: Path,
    ext_url_re: re.Pattern[str],
    pure_black_matcher: Callable[[str], bool] | re.Pattern[str],
    banned_font_re: re.Pattern[str],
    css_scanner: object,
) -> tuple[bool, str, dict[str, object]]:
    """Strictly parse standalone SVG via ElementTree and inspect geometry/primitives/anti-slop."""
    cache_key = f"svg_board::{svg_path}"
    if cache_key in collector.cache:
        return collector.cache[cache_key]

    raw, err = read_utf8_strict(svg_path)
    if raw is None:
        res = (False, err or f"Missing SVG board: {svg_path}", {})
        collector.cache[cache_key] = res
        return res
    if len(raw.encode("utf-8")) < 500:
        res = (False, f"{svg_path.name} too small ({len(raw)} chars < 500B stub floor)", {})
        collector.cache[cache_key] = res
        return res
    try:
        root = ET.fromstring(raw)
    except ET.ParseError as exc:
        res = (False, f"{svg_path.name} XML ParseError: {exc}", {})
        collector.cache[cache_key] = res
        return res

    local_root = root.tag.split("}")[-1]
    if local_root != "svg":
        res = (False, f"{svg_path.name} root element is <{local_root}>, expected <svg>", {})
        collector.cache[cache_key] = res
        return res

    vb = root.attrib.get("viewBox", "").strip()
    parts = [p for p in re.split(r"[\s,]+", vb) if p]
    if len(parts) != 4:
        res = (False, f"{svg_path.name} missing valid 4-number viewBox ({vb!r})", {})
        collector.cache[cache_key] = res
        return res
    try:
        _, _, w, h = (float(x) for x in parts)
    except ValueError:
        res = (False, f"{svg_path.name} non-numeric viewBox ({vb!r})", {})
        collector.cache[cache_key] = res
        return res
    if w < 200 or h < 150:
        res = (False, f"{svg_path.name} degenerate viewBox dimensions ({w}x{h})", {})
        collector.cache[cache_key] = res
        return res

    is_pure_black: Callable[[str], bool]
    if callable(pure_black_matcher):
        is_pure_black = pure_black_matcher
    else:
        is_pure_black = lambda s: bool(pure_black_matcher.search(s))

    prim_counts: Counter[str] = Counter()
    texts: list[str] = []
    ext_hits: list[str] = []
    antislop_hits: list[str] = []
    scan_fn = css_scanner

    for elem in root.iter():
        etag = elem.tag.split("}")[-1]
        prim_counts[etag] += 1
        if elem.text and elem.text.strip():
            texts.append(elem.text.strip())
        for k, v in elem.attrib.items():
            kl = k.split("}")[-1].lower()
            vs = v.strip()
            if kl in ("href", "xlink:href", "src") and ext_url_re.match(vs):
                ext_hits.append(f"<{etag} {kl}={vs!r}>")
            if kl in _SVG_COLOR_ATTRS and is_pure_black(vs):
                antislop_hits.append(f"<{etag} {kl}={vs!r}> pure black")
            if kl in _SVG_FONT_ATTRS and banned_font_re.search(vs):
                antislop_hits.append(f"<{etag} {kl}={vs!r}> banned font")
            if kl == "style" and vs and callable(scan_fn):
                srep = scan_fn(f"{svg_path.name}:<{etag} style>", vs)
                antislop_hits.extend(
                    srep.pure_black_hits + srep.banned_font_hits + srep.purple_gradient_hits
                )
                ext_hits.extend(srep.external_css_url_hits)
        if etag == "style" and elem.text and callable(scan_fn):
            rep = scan_fn(svg_path.name, elem.text)
            antislop_hits.extend(
                rep.pure_black_hits + rep.banned_font_hits + rep.purple_gradient_hits
            )
            ext_hits.extend(rep.external_css_url_hits)

    vector_total = sum(
        prim_counts[k]
        for k in ("rect", "path", "circle", "ellipse", "line", "polyline", "polygon", "g", "text")
    )
    meta: dict[str, object] = {
        "raw": raw,
        "width": w,
        "height": h,
        "vector_total": vector_total,
        "text_count": prim_counts["text"] + prim_counts["tspan"],
        "joined_text": " ".join(texts),
        "ext_hits": ext_hits,
        "antislop_hits": antislop_hits,
    }
    if vector_total < 8 or int(meta["text_count"]) < 2:
        res = (
            False,
            f"{svg_path.name} insufficient vector primitives ({vector_total}) or labels ({meta['text_count']})",
            meta,
        )
        collector.cache[cache_key] = res
        return res
    res = (True, f"{svg_path.name} valid XML SVG ({int(w)}x{int(h)}, {vector_total} primitives)", meta)
    collector.cache[cache_key] = res
    return res
