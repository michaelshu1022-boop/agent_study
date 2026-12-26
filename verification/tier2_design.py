from __future__ import annotations

import re

from analyzers_design import (
    CssAntiSlopReport,
    ParsedHtmlDoc,
    effective_css_for_html,
    has_dom_aria_live,
    has_dom_interactive_aria,
    has_nonempty_focus_visible_rule,
    has_nonempty_reduced_motion_rule,
    scan_css_antislop,
    scan_html_css_antislop,
    validate_js_blocks_node_check,
    validate_svg_board,
)
from models import SuiteCollector, read_utf8_strict
from tier1_design import _html_corpus, _load_html
from tier2_round2_platform import _find_extension_lottie_prescriptions, _has_explicit_extension_lottie_ban
from tier2_skills_catalog import walk_no_follow


def _check_semantic_dom(doc: ParsedHtmlDoc | None, err: str | None, min_buttons: int) -> tuple[bool, str]:
    if doc is None:
        return False, err or "Missing HTML file"
    has_main = doc.tag_counts["main"] >= 1
    has_nav = (doc.tag_counts["nav"] + doc.tag_counts["header"]) >= 1
    has_sec = (doc.tag_counts["section"] + doc.tag_counts["article"]) >= 1
    btns = doc.tag_counts["button"]
    clicks = doc.non_semantic_click_hits
    ok = has_main and has_nav and has_sec and btns >= min_buttons and not clicks
    return ok, f"main={has_main}, nav/hdr={has_nav}, sec/art={has_sec}, buttons={btns}(>={min_buttons}), div_onclick={clicks}"


def _check_a11y_and_theme(c: SuiteCollector, doc: ParsedHtmlDoc | None, err: str | None) -> tuple[bool, str]:
    if doc is None:
        return False, err or "Missing HTML file"
    eff = effective_css_for_html(doc, c.root)
    fv = has_nonempty_focus_visible_rule(eff)
    rm = has_nonempty_reduced_motion_rule(eff)
    live = has_dom_aria_live(doc)
    disc = has_dom_interactive_aria(doc)
    has_dt_dom = any("data-theme" in e.attrs for e in doc.elements)
    js_blob = "\n".join(code for _, _, code in doc.script_blocks)
    theme = has_dt_dom or "data-theme" in (js_blob + eff) or bool(re.search(r"prefers-color-scheme\s*:\s*dark", eff, re.I))
    ok = fv and rm and live and disc and theme
    return ok, f"focus_visible={fv}, reduced_motion={rm}, aria_live={live}, aria_ctrl={disc}, theme={theme}"


def _check_direction_offline(
    c: SuiteCollector, html_rel: str, svg_rel: str
) -> tuple[bool, str]:
    doc, err = _load_html(c, html_rel)
    if doc is None:
        return False, err or f"Missing {html_rel}"
    h_rep = scan_html_css_antislop(doc, c.root)
    _, smsg, meta = validate_svg_board(c, c.root / svg_rel)
    svg_ext = list(meta.get("ext_hits", [])) if isinstance(meta.get("ext_hits"), list) else []
    if not meta and not (c.root / svg_rel).is_file():
        return False, smsg
    hits = h_rep.read_error_hits + doc.external_resource_hits + h_rep.external_css_url_hits + svg_ext
    return (not hits, "0 external URLs" if not hits else f"External/unreadable CSS: {hits[:5]}")


def _check_direction_antislop(
    c: SuiteCollector, html_rel: str, svg_rel: str
) -> tuple[bool, str]:
    doc, err = _load_html(c, html_rel)
    if doc is None:
        return False, err or f"Missing {html_rel}"
    h_rep = scan_html_css_antislop(doc, c.root)
    _, _, meta = validate_svg_board(c, c.root / svg_rel)
    svg_slop = list(meta.get("antislop_hits", [])) if isinstance(meta.get("antislop_hits"), list) else []
    hits = h_rep.read_error_hits + h_rep.pure_black_hits + h_rep.banned_font_hits + h_rep.purple_gradient_hits + svg_slop
    return (not hits, "0 #000000 / Inter / purple-gradient violations" if not hits else f"Slop/read hits: {hits[:5]}")


def _check_svg_and_inline_svgs(
    c: SuiteCollector, html_rel: str, svg_rel: str
) -> tuple[bool, str]:
    doc, err = _load_html(c, html_rel)
    if doc is None:
        return False, err or f"Missing {html_rel}"
    svg_ok, smsg, _ = validate_svg_board(c, c.root / svg_rel)
    if not svg_ok:
        return False, smsg
    unclosed = doc.unclosed_svg_count
    empty_inline = [s.line for s in doc.inline_svgs if not s.closed or len(s.child_tags) == 0]
    ok = unclosed == 0 and not empty_inline
    return ok, f"{smsg}; inline_svgs={len(doc.inline_svgs)}, unclosed={unclosed}, empty_inline={empty_inline}"


def _scan_all_design_css(root_design_files: list) -> CssAntiSlopReport:
    pb, bf, pg, eu, errs = [], [], [], [], []
    for css_p in root_design_files:
        if css_p.suffix.lower() != ".css":
            continue
        txt, err = read_utf8_strict(css_p)
        if txt is None:
            errs.append(f"{css_p.name}: {err or 'unreadable CSS'}")
            continue
        rep = scan_css_antislop(css_p.name, txt)
        pb.extend(rep.pure_black_hits)
        bf.extend(rep.banned_font_hits)
        pg.extend(rep.purple_gradient_hits)
        eu.extend(rep.external_css_url_hits)
    return CssAntiSlopReport(pb, bf, pg, eu, errs)


def run_tier2_design(c: SuiteCollector) -> None:
    root = c.root
    tokens_raw, tokens_err = read_utf8_strict(root / "design" / "styles" / "tokens.css")
    _, des_files = walk_no_follow(root / "design")
    all_css_rep = _scan_all_design_css(sorted(des_files)) if tokens_raw is not None else None
    idx_doc, idx_err = _load_html(c, "design/index.html")
    idx_rep = scan_html_css_antislop(idx_doc, root) if idx_doc else None

    # --- F16: Hub & Shared Tokens Anti-Slop, Offline, A11y & Syntax Boundaries (6 checks) ---
    def _t2_f16_01() -> tuple[bool, str]:
        if all_css_rep is None or idx_rep is None:
            return False, tokens_err or idx_err or "Missing tokens.css or index.html"
        hits = all_css_rep.read_error_hits + idx_rep.read_error_hits + all_css_rep.pure_black_hits + idx_rep.pure_black_hits
        return (not hits, "0 #000000 / rgb(0,0,0) active CSS declarations" if not hits else f"Pure black / CSS read hits: {hits}")

    c.check("T2-F16-01", 2, "F16", "Zero #000000 / #000 pure-black CSS values in design/**/*.css and index.html", _t2_f16_01)

    def _t2_f16_02() -> tuple[bool, str]:
        if all_css_rep is None or idx_rep is None:
            return False, tokens_err or idx_err or "Missing tokens.css or index.html"
        read_errs = all_css_rep.read_error_hits + idx_rep.read_error_hits
        fonts = all_css_rep.banned_font_hits + idx_rep.banned_font_hits
        grads = all_css_rep.purple_gradient_hits + idx_rep.purple_gradient_hits
        return (not read_errs and not fonts and not grads, f"read_errors={read_errs}, banned_fonts={fonts}, purple_gradients={grads}")

    c.check("T2-F16-02", 2, "F16", "Zero Inter/Roboto font declarations and zero purple neon gradients in design/**/*.css & index.html", _t2_f16_02)

    def _t2_f16_03() -> tuple[bool, str]:
        if all_css_rep is None or idx_doc is None or idx_rep is None:
            return False, tokens_err or idx_err or "Missing tokens.css or index.html"
        hits = all_css_rep.read_error_hits + idx_rep.read_error_hits + idx_doc.external_resource_hits + all_css_rep.external_css_url_hits + idx_rep.external_css_url_hits
        return (not hits, "0 external CDN/network URLs in design/**/*.css & index.html" if not hits else f"External / CSS read: {hits}")

    c.check("T2-F16-03", 2, "F16", "100% offline self-containment across design/**/*.css and design/index.html", _t2_f16_03)

    def _t2_f16_04() -> tuple[bool, str]:
        sem_ok, sem_msg = _check_semantic_dom(idx_doc, idx_err, min_buttons=2)
        css_clean = re.sub(r"/\*.*?\*/", "", tokens_raw or "", flags=re.S)
        hidden_ok = bool(re.search(r"\[hidden\][^{]*\{[^}]*display\s*:\s*none\s*!important", css_clean, re.I | re.S))
        return (sem_ok and hidden_ok, f"{sem_msg}, tokens_hidden_rule={hidden_ok}")

    c.check(
        "T2-F16-04", 2, "F16",
        "Semantic HTML5 landmarks, zero <div/span onclick> in index.html & [hidden] { display: none !important } in tokens.css",
        _t2_f16_04,
    )

    c.check(
        "T2-F16-05", 2, "F16",
        "Accessibility primitives (:focus-visible, prefers-reduced-motion, aria-live) in design/index.html",
        lambda: _check_a11y_and_theme(c, idx_doc, idx_err),
    )

    def _t2_f16_06() -> tuple[bool, str]:
        if idx_doc is None:
            return False, idx_err or "Missing index.html"
        js_ok, jmsg = validate_js_blocks_node_check(c, idx_doc)
        svg_ok = idx_doc.unclosed_svg_count == 0
        return (js_ok and svg_ok, f"{jmsg}; unclosed_svgs={idx_doc.unclosed_svg_count}")

    c.check("T2-F16-06", 2, "F16", "Valid JS syntax (node --check) and closed inline SVGs in design/index.html", _t2_f16_06)

    # --- F17..F20 & F27: Direction A..E Boundary Matrix (5 x 6 = 30 checks) ---
    directions = (
        ("F17", "17", "design/direction-a-craft-notebook.html", "design/assets/direction-a-board.svg", 3),
        ("F18", "18", "design/direction-b-duolingo-quest.html", "design/assets/direction-b-board.svg", 4),
        ("F19", "19", "design/direction-c-bento-harness-lab.html", "design/assets/direction-c-board.svg", 4),
        ("F20", "20", "design/direction-d-flash-clinic.html", "design/assets/direction-d-board.svg", 4),
        ("F27", "27", "design/direction-e-widgets-island-lottie.html", "design/assets/direction-e-board.svg", 6),
    )

    for feat, num, h_rel, s_rel, min_btns in directions:
        c.check(
            f"T2-F{num}-01", 2, feat,
            f"Zero external http/https URLs across {h_rel} and {s_rel}",
            lambda hr=h_rel, sr=s_rel: _check_direction_offline(c, hr, sr),
        )
        c.check(
            f"T2-F{num}-02", 2, feat,
            f"Zero #000000, Inter/Roboto, or purple-neon gradients in {h_rel} and {s_rel}",
            lambda hr=h_rel, sr=s_rel: _check_direction_antislop(c, hr, sr),
        )
        c.check(
            f"T2-F{num}-03", 2, feat,
            f"Semantic HTML5 landmarks, >={min_btns} <button>s, and zero <div/span onclick> in {h_rel}",
            lambda hr=h_rel, mb=min_btns: _check_semantic_dom(*_load_html(c, hr), min_buttons=mb),
        )
        c.check(
            f"T2-F{num}-04", 2, feat,
            f"Accessibility (:focus-visible, prefers-reduced-motion, aria-live) & theme support in {h_rel}",
            lambda hr=h_rel: _check_a11y_and_theme(c, *_load_html(c, hr)),
        )

        def _js_chk(hr: str = h_rel) -> tuple[bool, str]:
            doc, err = _load_html(c, hr)
            if doc is None:
                return False, err or f"Missing {hr}"
            return validate_js_blocks_node_check(c, doc)

        c.check(
            f"T2-F{num}-05", 2, feat,
            f"All inline/local JS scripts in {h_rel} pass node --check syntax verification",
            _js_chk,
        )
        c.check(
            f"T2-F{num}-06", 2, feat,
            f"Strict XML ElementTree parse on {s_rel} and closed non-empty inline SVGs in {h_rel}",
            lambda hr=h_rel, sr=s_rel: _check_svg_and_inline_svgs(c, hr, sr),
        )

    def _t2_f27_07() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-e-widgets-island-lottie.html")
        if doc is None:
            return False, err or "Missing direction-e-widgets-island-lottie.html"
        blob = _html_corpus(doc)
        js_blob = "\n".join(code for _, _, code in doc.script_blocks)
        no_stubs = not re.search(r"Lorem\s+ipsum|\b(?:TBD|FIXME)\b|TODO\s*[:：]|\[TODO", blob, re.I)
        theme_sync = "data-theme" in blob and bool(
            re.search(r"postMessage|addEventListener\s*\(\s*['\"]message['\"]", js_blob)
        )
        zero_lottie_ext = _has_explicit_extension_lottie_ban(blob) and not _find_extension_lottie_prescriptions(
            "direction-e", blob
        )
        return (
            no_stubs and theme_sync and zero_lottie_ext,
            f"no_stubs={no_stubs}, postMessage_theme_sync={theme_sync}, zero_lottie_ext_honesty={zero_lottie_ext}",
        )

    c.check(
        "T2-F27-07", 2, "F27",
        "Direction E enforces zero-Lottie extension honesty, postMessage Light/Dark sync, and zero stubs",
        _t2_f27_07,
    )
