from __future__ import annotations

import re

from models import SuiteCollector
from p1_p2_dag_isolation import audit_project_yml, extract_top_level_symbols
from p1_p2_display_p3_wcag import audit_display_p3_wcag_contrast
from p1_p2_swift_lexer import (
    SwiftFileEntry,
    filter_entries,
    find_matching_brace,
    get_swift_entries,
)
from p1_p2_swift_rules import extract_paren_args
from p1_p2_swift_static import audit_availability_guards

_STYLE_STRUCT_RE = re.compile(
    r"\bstruct\s+([A-Za-z_]\w*)(?:\s*<[^>]*>)?\s*:\s*[^{]*\b(?:ButtonStyle|ToggleStyle|LabelStyle)\b[^{]*\{"
)
_STYLE_BANNED_WRAPPER_RE = re.compile(r"@(Environment|State|FocusState|ScaledMetric)\b")
_IDENT_RE = re.compile(r"(?<!\.)\b([A-Z][A-Za-z0-9_]*)\b")
_STATE_VAR_RE = re.compile(r"@State\s+(?:(?:private|fileprivate|internal)\s+)?var\s+([A-Za-z_]\w*)")


# ---------------------------------------------------------------------------
# GAP-01: Style-Struct @Environment/@State/@FocusState/@ScaledMetric Ban
# ---------------------------------------------------------------------------


def audit_style_struct_property_wrappers(
    entries: dict[str, SwiftFileEntry],
    prefixes: tuple[str, ...] = ("AgentStudy/", "AgentStudyWidget/"),
) -> list[str]:
    """Reject @Environment/@State/@FocusState/@ScaledMetric directly on ButtonStyle/ToggleStyle/LabelStyle."""
    matched = filter_entries(entries, prefixes)
    if not matched:
        return [f"No Swift files found under {', '.join(prefixes)}"]
    issues: list[str] = []
    for entry in matched:
        if entry.lex is None:
            continue
        code = entry.lex.code
        for m in _STYLE_STRUCT_RE.finditer(code):
            struct_name = m.group(1)
            open_b = m.end() - 1
            close_b = find_matching_brace(code, open_b)
            if close_b == -1:
                continue
            # Keep only depth-0 declarations directly inside the style struct (ignore nested View structs)
            depth = 0
            top_chars: list[str] = []
            for ch in code[open_b + 1 : close_b]:
                if ch == "{":
                    depth += 1
                    top_chars.append(" ")
                elif ch == "}":
                    depth = max(0, depth - 1)
                    top_chars.append(" ")
                elif depth == 0:
                    top_chars.append(ch)
                else:
                    top_chars.append("\n" if ch == "\n" else " ")
            top_body = "".join(top_chars)
            base_line = code.count("\n", 0, open_b + 1)
            for wm in _STYLE_BANNED_WRAPPER_RE.finditer(top_body):
                ln = base_line + top_body.count("\n", 0, wm.start()) + 1
                issues.append(
                    f"{entry.rel_path}:{ln} style struct {struct_name} declares @{wm.group(1)} directly "
                    "(must live inside a nested View struct)"
                )
    return issues


# ---------------------------------------------------------------------------
# GAP-02 / E3: AgentStudyWidgetExtension Target Symbol-Closure Guard
# ---------------------------------------------------------------------------


def _parse_widget_swift_sources(wid_blk: str) -> list[str]:
    """Extract non-resource `path:` entries from AgentStudyWidgetExtension's `sources:` block."""
    src_paths: list[str] = []
    in_sources = False
    cur_path: str | None = None
    cur_is_res = False
    for line in wid_blk.splitlines():
        st = line.strip()
        if not st:
            continue
        indent = len(line) - len(line.lstrip(" "))
        if indent == 4 and st.endswith(":"):
            if cur_path and not cur_is_res:
                src_paths.append(cur_path)
                cur_path = None
            in_sources = st == "sources:"
            continue
        if in_sources:
            m = re.match(r"-\s*path:\s*(\S+)", st)
            if m:
                if cur_path and not cur_is_res:
                    src_paths.append(cur_path)
                cur_path = m.group(1)
                cur_is_res = False
            elif st.startswith("buildPhase:") and "resources" in st:
                cur_is_res = True
    if cur_path and not cur_is_res:
        src_paths.append(cur_path)
    return src_paths


def audit_widget_target_symbol_closure(
    collector: SuiteCollector, entries: dict[str, SwiftFileEntry]
) -> list[str]:
    """Verify every Swift source compiled into AgentStudyWidgetExtension references 0 app-only types."""
    proj = audit_project_yml(collector)
    wid_blk = proj.targets.get("AgentStudyWidgetExtension", "")
    if not wid_blk:
        return ["project.yml missing AgentStudyWidgetExtension target"]
    allow_paths = _parse_widget_swift_sources(wid_blk)
    if not allow_paths:
        return ["AgentStudyWidgetExtension sources allowlist is empty in project.yml"]

    prod = filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/"))
    if not prod:
        return ["No production Swift files found under root"]

    widget_entries: list[SwiftFileEntry] = []
    app_only_entries: list[SwiftFileEntry] = []
    for e in prod:
        in_wid = any(e.rel_path == sp or e.rel_path.startswith(sp.rstrip("/") + "/") for sp in allow_paths)
        if in_wid:
            widget_entries.append(e)
        else:
            app_only_entries.append(e)

    if not widget_entries or not app_only_entries:
        return [
            f"Incomplete target split: widget_files={len(widget_entries)}, app_only_files={len(app_only_entries)}"
        ]

    wid_defined: set[str] = set()
    wid_file_own: dict[str, set[str]] = {}
    for e in widget_entries:
        if e.lex is None:
            continue
        syms = {name for name, _, _ in extract_top_level_symbols(e.lex)}
        wid_file_own[e.rel_path] = syms
        wid_defined |= syms

    app_only_symbols: dict[str, str] = {}
    for e in app_only_entries:
        if e.lex is None:
            continue
        for name, vis, _ in extract_top_level_symbols(e.lex):
            if vis not in ("private", "fileprivate") and name not in wid_defined:
                app_only_symbols.setdefault(name, e.rel_path)

    issues: list[str] = []
    for e in widget_entries:
        if e.lex is None:
            continue
        code = e.lex.code
        own = wid_file_own.get(e.rel_path, set())
        seen: set[str] = set()
        for m in _IDENT_RE.finditer(code):
            sym = m.group(1)
            if sym in own or sym not in app_only_symbols or sym in seen:
                continue
            seen.add(sym)
            ln = code.count("\n", 0, m.start()) + 1
            issues.append(
                f"{e.rel_path}:{ln} Widget target references main-app-only type {sym} ({app_only_symbols[sym]})"
            )
    return issues


# ---------------------------------------------------------------------------
# GAP-03 / E2: iOS 18+ .count(where:) & Swift 6 withAnimation / @MainActor Guard
# ---------------------------------------------------------------------------


def audit_swift6_concurrency_and_count_where(entries: dict[str, SwiftFileEntry]) -> list[str]:
    """Check unguarded .count(where:), unisolated withAnimation completion @State mutations & RaycastCommandBarView."""
    prod = filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/"))
    if not prod:
        return ["No production Swift files found under root"]
    issues: list[str] = []

    for e in prod:
        if e.lex is None:
            continue
        code = e.lex.code
        for ln, api, req, eff in audit_availability_guards(code):
            if api == ".count(where:)":
                issues.append(f"{e.rel_path}:{ln} unguarded .count(where:) requires iOS {req} (active={eff})")

        state_vars = set(_STATE_VAR_RE.findall(code))
        if state_vars and "withAnimation" in code:
            for m in re.finditer(r"\bwithAnimation\s*\(", code):
                args, after_p = extract_paren_args(code, m.end() - 1)
                comp_bodies: list[tuple[int, str]] = []
                for cm in re.finditer(r"\bcompletion\s*:\s*\{", args):
                    cb_open = cm.end() - 1
                    cb_close = find_matching_brace(args, cb_open)
                    if cb_close != -1:
                        comp_bodies.append((m.end() + cb_open, args[cb_open + 1 : cb_close]))
                tail = code[after_p:]
                tm = re.match(r"\s*\{", tail)
                if tm:
                    body_open = after_p + tm.end() - 1
                    body_close = find_matching_brace(code, body_open)
                    if body_close != -1:
                        cm2 = re.match(r"\s*completion\s*:\s*\{", code[body_close + 1 :])
                        if cm2:
                            cb_open = body_close + 1 + cm2.end() - 1
                            cb_close = find_matching_brace(code, cb_open)
                            if cb_close != -1:
                                comp_bodies.append((cb_open, code[cb_open + 1 : cb_close]))
                for pos, cbody in comp_bodies:
                    if "@MainActor" in cbody or "MainActor.assumeIsolated" in cbody:
                        continue
                    for sv in sorted(state_vars):
                        mut_pat = rf"\b{re.escape(sv)}\b\s*(?:=(?!=)|\+=|-=|\*=|/=|\.\s*(?:toggle|append|remove|insert)\s*\()"
                        if re.search(mut_pat, cbody):
                            ln = code.count("\n", 0, pos) + 1
                            issues.append(
                                f"{e.rel_path}:{ln} unisolated withAnimation completion mutates @State '{sv}' without @MainActor"
                            )
                            break

    rc = entries.get("AgentStudy/DesignSystem/RaycastCommandBarView.swift")
    if rc is None or rc.lex is None:
        issues.append("Missing AgentStudy/DesignSystem/RaycastCommandBarView.swift")
    else:
        rcode = rc.lex.code
        has_prop = bool(re.search(r"onActivate\s*:\s*@MainActor\s*\(\s*\)\s*->\s*Void", rcode))
        has_init = bool(
            re.search(
                r"onActivate\s*:\s*(?:@escaping\s+@MainActor|@MainActor\s+@escaping)\s*\(\s*\)\s*->\s*Void",
                rcode,
            )
        )
        if not (has_prop and has_init):
            issues.append("RaycastCommandBarView.onActivate must be annotated @MainActor () -> Void")
    return issues


# ---------------------------------------------------------------------------
# GAP-05 / E4: chapterPreview Ban, AX5 Rigid SF Symbol Frame & Full Date() Ban
# ---------------------------------------------------------------------------


def _image_direct_modifier_chain(code: str, after_img_paren: int) -> str:
    """Walk dot-chained modifiers directly attached to Image(systemName:), handling nested parens."""
    n = len(code)
    limit = min(n, after_img_paren + 420)
    i = after_img_paren
    while i < limit:
        j = i
        while j < limit and code[j].isspace():
            j += 1
        if j >= limit or code[j] != ".":
            break
        k = j + 1
        while k < limit and code[k].isspace():
            k += 1
        id_m = re.match(r"[A-Za-z_]\w*", code[k:limit])
        if not id_m:
            break
        k += id_m.end()
        while k < limit and code[k].isspace():
            k += 1
        if k < limit and code[k] == "(":
            _, after_p = extract_paren_args(code, k)
            i = after_p
        else:
            i = k
    return code[after_img_paren:i]


def audit_retired_routes_ax5_and_dates(entries: dict[str, SwiftFileEntry]) -> list[str]:
    """Enforce zero chapterPreview, zero rigid literal .frame on Image(systemName:), and zero Date() repo-wide."""
    all_swift = filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/", "Tests/AgentStudyTests/"))
    if not all_swift:
        return ["No Swift files found under AgentStudy/, AgentStudyWidget/, or Tests/AgentStudyTests/"]
    issues: list[str] = []

    for e in all_swift:
        if e.lex is None:
            continue
        code = e.lex.code
        for m in re.finditer(r"\bchapterPreview\b", code):
            ln = code.count("\n", 0, m.start()) + 1
            issues.append(f"{e.rel_path}:{ln} references retired AppDestination.chapterPreview")
        for m in re.finditer(r"\bDate\s*\(\s*\)", code):
            ln = code.count("\n", 0, m.start()) + 1
            issues.append(f"{e.rel_path}:{ln} uses legacy Date() instead of Date.now / .now")
        if e.rel_path.startswith("AgentStudy/"):
            for m in re.finditer(r"\bImage\s*\(\s*systemName\s*:", code):
                open_p = code.find("(", m.start())
                _, after_p = extract_paren_args(code, open_p)
                chain = _image_direct_modifier_chain(code, after_p)
                if ".resizable(" in chain:
                    continue
                for fm in re.finditer(r"\.\s*frame\s*\(", chain):
                    fargs, _ = extract_paren_args(chain, fm.end() - 1)
                    if re.search(r"(?<![A-Za-z_])(?:width|height)\s*:\s*\d+(?:\.\d+)?\b", fargs):
                        ln = code.count("\n", 0, m.start()) + 1
                        issues.append(
                            f"{e.rel_path}:{ln} rigid literal .frame({fargs.strip()}) directly on Dynamic Type Image(systemName:)"
                        )
    return issues


# ---------------------------------------------------------------------------
# GAP-06 / E5: NavigationStack .id(activeTab), .worldOverview Chrome & Cold-Start
# ---------------------------------------------------------------------------


def audit_navigation_identity_and_cold_start(entries: dict[str, SwiftFileEntry]) -> list[str]:
    """Verify RegularSplitShellView .id(activeTab), pushed .worldOverview chrome & AppStateStore serialization."""
    issues: list[str] = []
    rs = entries.get("AgentStudy/App/RegularSplitShellView.swift")
    if rs is None or rs.lex is None:
        issues.append("Missing AgentStudy/App/RegularSplitShellView.swift")
    else:
        rcode = rs.lex.code
        found_id = False
        for m in re.finditer(r"\bNavigationStack\s*\(", rcode):
            _, after_p = extract_paren_args(rcode, m.end() - 1)
            bm = re.match(r"\s*\{", rcode[after_p:])
            if not bm:
                continue
            b_open = after_p + bm.end() - 1
            b_close = find_matching_brace(rcode, b_open)
            if b_close == -1:
                continue
            mod_tail = rcode[b_close + 1 : b_close + 160].split("}", 1)[0]
            if re.search(r"\.\s*id\s*\(\s*(?:activeTab|(?:appState|store)\.selectedTab)\s*\)", mod_tail):
                found_id = True
                break
        if not found_id:
            issues.append("RegularSplitShellView NavigationStack missing .id(activeTab) tab isolation")

    pm = entries.get("AgentStudy/Features/PathMap/PathMapScreenView.swift")
    if pm is None or pm.lex is None:
        issues.append("Missing AgentStudy/Features/PathMap/PathMapScreenView.swift")
    else:
        pcode = pm.lex.code
        if not (
            re.search(r"\bhidesNavigationBar\s*:\s*Bool\b", pcode)
            and re.search(r"\bif\s+hidesNavigationBar\b", pcode)
        ):
            issues.append("PathMapScreenView must expose hidesNavigationBar: Bool guarding .adaptiveNavigationBarHidden()")

    rt = entries.get("AgentStudy/App/AppDestinationRouterView.swift")
    if rt is None or rt.lex is None:
        issues.append("Missing AgentStudy/App/AppDestinationRouterView.swift")
    else:
        rtcode = rt.lex.code
        wm = re.search(r"\bcase\s+\.worldOverview\b", rtcode)
        if not wm:
            issues.append("AppDestinationRouterView missing case .worldOverview")
        else:
            seg = rtcode[wm.start() : wm.start() + 360]
            next_case = re.search(r"\bcase\s+\.", seg[10:])
            if next_case:
                seg = seg[: 10 + next_case.start()]
            if not re.search(r"hidesNavigationBar\s*:\s*false\b", seg):
                issues.append("AppDestinationRouterView .worldOverview must pass hidesNavigationBar: false")

    st = entries.get("AgentStudy/Models/AppStateStore.swift")
    if st is None or st.lex is None:
        issues.append("Missing AgentStudy/Models/AppStateStore.swift")
    else:
        scode = st.lex.code
        if "activeLoadTask" not in scode or "vaultCards.isEmpty" not in scode:
            issues.append("AppStateStore must serialize loadInitialDataIfNeeded() via activeLoadTask & check vaultCards.isEmpty")
    return issues


def run_tier2_hardening(collector: SuiteCollector) -> None:
    """Register Tier-2 white-box adversarial hardening guards (GAP-01..GAP-06 / E1..E5)."""
    entries = get_swift_entries(collector)

    def t2_f15_11() -> tuple[bool, str]:
        hits = audit_style_struct_property_wrappers(entries)
        return (not hits, "; ".join(hits[:6]) if hits else "Zero direct @Environment/@State/@FocusState/@ScaledMetric on ButtonStyle/ToggleStyle/LabelStyle")

    def t2_f15_12() -> tuple[bool, str]:
        hits = audit_widget_target_symbol_closure(collector, entries)
        return (not hits, "; ".join(hits[:6]) if hits else "AgentStudyWidgetExtension project.yml sources have 0 main-app-only symbol leaks")

    def t2_f15_13() -> tuple[bool, str]:
        hits = audit_swift6_concurrency_and_count_where(entries)
        return (not hits, "; ".join(hits[:6]) if hits else "Zero unguarded .count(where:), zero unisolated withAnimation completion @State mutations, @MainActor RaycastCommandBarView")

    def t2_f04_06() -> tuple[bool, str]:
        hits = audit_display_p3_wcag_contrast(collector.root, entries)
        return (not hits, "; ".join(hits[:6]) if hits else "Display P3 CIE XYZ WCAG 2.1 contrast passed across 13 tones, RaycastSquircleIconView, WorldActSwitcherBarView, InkSecondary & CTA")

    def t2_f13_07() -> tuple[bool, str]:
        hits = audit_retired_routes_ax5_and_dates(entries)
        return (not hits, "; ".join(hits[:6]) if hits else "Zero chapterPreview refs, zero AX5 rigid literal Image(systemName:) frames, zero Date() across App/Widget/Tests")

    def t2_f13_08() -> tuple[bool, str]:
        hits = audit_navigation_identity_and_cold_start(entries)
        return (not hits, "; ".join(hits[:6]) if hits else "RegularSplitShellView .id(activeTab), pushed .worldOverview chrome & AppStateStore activeLoadTask/vaultCards.isEmpty verified")

    collector.check("T2-F15-11", 2, "F15", "Style structs forbid direct @Environment/@State/@FocusState/@ScaledMetric (GAP-01)", t2_f15_11)
    collector.check("T2-F15-12", 2, "F15", "AgentStudyWidgetExtension project.yml sources satisfy strict app-only symbol closure (GAP-02)", t2_f15_12)
    collector.check("T2-F15-13", 2, "F15", "iOS 18 .count(where:) & Swift 6 withAnimation completion / @MainActor callback guard (GAP-03)", t2_f15_13)
    collector.check("T2-F04-06", 2, "F04", "Display P3 CIE XYZ WCAG 2.1 contrast gate across 13 tones, Badges, Squircle Icon & Switcher (GAP-04)", t2_f04_06)
    collector.check("T2-F13-07", 2, "F13", "Zero chapterPreview, zero AX5 rigid SF Symbol frames, zero Date() across App/Widget/Tests (GAP-05)", t2_f13_07)
    collector.check("T2-F13-08", 2, "F13", "RegularSplitShellView .id(activeTab), pushed .worldOverview chrome & AppStateStore cold-start guard (GAP-06)", t2_f13_08)
