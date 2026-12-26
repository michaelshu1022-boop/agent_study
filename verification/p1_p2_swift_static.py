from __future__ import annotations

import re

from p1_p2_swift_init import check_explicit_inits
from p1_p2_swift_lexer import find_matching_brace
from p1_p2_swift_rules import (
    audit_swiftui_pro_rules,
    extract_paren_args,
    filter_sw_hits,
)

# ---------------------------------------------------------------------------
# Two-Tier #available(iOS 18.0, *) / #available(iOS 26.0, *) Guard Audit
# ---------------------------------------------------------------------------

MONITORED_AVAILABILITY_APIS: tuple[tuple[int, str, re.Pattern[str]], ...] = (
    (18, ".toolbarVisibility(", re.compile(r"\.\s*toolbarVisibility\s*\(")),
    (18, ".toolbarBackgroundVisibility(", re.compile(r"\.\s*toolbarBackgroundVisibility\s*\(")),
    (18, "MeshGradient", re.compile(r"\bMeshGradient\b")),
    (18, "Tab(", re.compile(r"(?<![.\w])Tab\s*\(")),
    (18, "TabSection(", re.compile(r"(?<![.\w])TabSection\s*\(")),
    (18, ".navigationTransition(.zoom", re.compile(r"\.\s*navigationTransition\s*\(\s*\.zoom\b")),
    (18, "ControlWidget", re.compile(r"\bControlWidget(?:Configuration)?\b")),
    (18, ".widgetAccentedRenderingMode(", re.compile(r"\.\s*widgetAccentedRenderingMode\s*\(")),
    (18, "\\.isActivityFullscreen", re.compile(r"\\\.\s*isActivityFullscreen\b")),
    (18, ".tabViewStyle(.sidebarAdaptable)", re.compile(r"\.\s*tabViewStyle\s*\(\s*\.sidebarAdaptable\b")),
    (18, ".count(where:)", re.compile(r"\.\s*count\s*\(\s*where\s*:")),
    (26, ".glassEffect(", re.compile(r"\.\s*glassEffect(?:ID|Union)?\s*\(")),
    (26, "GlassEffectContainer", re.compile(r"\bGlassEffectContainer\b")),
    (26, ".safeAreaBar(", re.compile(r"\.\s*safeAreaBar\s*\(")),
    (26, "ConcentricRectangle", re.compile(r"\bConcentricRectangle\b")),
    (26, ".tabBarMinimizeBehavior(", re.compile(r"\.\s*tabBarMinimizeBehavior\s*\(")),
    (26, "ForEach(_.enumerated())", re.compile(r"\bForEach\s*\(\s*(?!Array\s*\()[^,)]*\.enumerated\s*\(\s*\)")),
)

_DECL_KWS = frozenset(
    {
        "struct", "class", "enum", "actor", "extension", "protocol",
        "func", "var", "let", "init", "subscript", "typealias", "case",
    }
)


def _parse_ios_major(args: str) -> int:
    if re.search(r"\b(?:deprecated|unavailable|obsoleted)\b", args):
        return 0
    m = re.search(r"\biOS\s+(\d+)", args)
    return int(m.group(1)) if m else 0


def _is_guard_availability(code: str, hash_idx: int) -> bool:
    """Walk backward from `#available` skipping balanced `(...)`/`[...]` (with nested closures) to distinguish guard vs if."""
    p_depth = 0
    sq_depth = 0
    b_depth = 0
    top_rev: list[str] = []
    min_k = max(0, hash_idx - 600)
    k = hash_idx - 1
    while k >= min_k:
        ch = code[k]
        if ch == ")":
            p_depth += 1
            top_rev.append(" ")
        elif ch == "(":
            if p_depth > 0:
                p_depth -= 1
                top_rev.append(" ")
            else:
                break
        elif ch == "]":
            sq_depth += 1
            top_rev.append(" ")
        elif ch == "[":
            if sq_depth > 0:
                sq_depth -= 1
                top_rev.append(" ")
            else:
                break
        elif ch == "}":
            if p_depth > 0 or sq_depth > 0:
                b_depth += 1
            else:
                break
        elif ch == "{":
            if b_depth > 0:
                b_depth -= 1
            else:
                break
        elif p_depth == 0 and sq_depth == 0 and b_depth == 0:
            if ch == ";":
                break
            top_rev.append(ch)
        k -= 1
    clause = "".join(reversed(top_rev))
    gm = list(re.finditer(r"(?<!\.)\b(guard|if)\b", clause))
    return bool(gm and gm[-1].group(1) == "guard")


def build_ios_version_map(code: str) -> list[int]:
    """Compute effective minimum iOS major version at every char offset in lexed Swift code."""
    n = len(code)
    active = [17] * n
    brace_stack: list[list[int]] = [[17, 0]]
    paren_depth = 0
    pending_block_ios = 0
    pending_guard_else_ios = 0
    pending_is_decl = False
    decl_seen_kw = False
    i = 0

    while i < n:
        cur_ios = brace_stack[-1][0]
        ch = code[i]

        if ch in ("#", "@") and code[i + 1 : i + 10] == "available":
            j = i + 10
            while j < n and code[j].isspace():
                j += 1
            if j < n and code[j] == "(":
                args, end_j = extract_paren_args(code, j)
                ver = _parse_ios_major(args)
                for k in range(i, end_j):
                    active[k] = cur_ios
                if ver > 17:
                    if ch == "#":
                        if _is_guard_availability(code, i):
                            pending_guard_else_ios = max(pending_guard_else_ios, ver)
                        else:
                            pending_block_ios = max(pending_block_ios, ver)
                            pending_is_decl = False
                    else:
                        pending_block_ios = max(pending_block_ios, ver)
                        pending_is_decl = True
                        decl_seen_kw = False
                i = end_j
                continue

        if pending_is_decl and paren_depth == 0:
            if ch == ";":
                pending_block_ios = 0
                pending_is_decl = False
                decl_seen_kw = False
            elif ch.isalpha() or ch == "_":
                j = i + 1
                while j < n and (code[j].isalnum() or code[j] == "_"):
                    j += 1
                if code[i:j] in _DECL_KWS:
                    if decl_seen_kw:
                        pending_block_ios = 0
                        pending_is_decl = False
                        decl_seen_kw = False
                    else:
                        decl_seen_kw = True
                for k in range(i, j):
                    active[k] = max(cur_ios, pending_block_ios) if pending_is_decl else cur_ios
                i = j
                continue

        if ch == "(":
            paren_depth += 1
            active[i] = cur_ios
        elif ch == ")":
            paren_depth = max(0, paren_depth - 1)
            active[i] = cur_ios
        elif ch == "{":
            if paren_depth == 0:
                if pending_guard_else_ios > 0:
                    brace_stack.append([cur_ios, pending_guard_else_ios])
                    pending_guard_else_ios = 0
                elif pending_block_ios > 0:
                    brace_stack.append([max(cur_ios, pending_block_ios), 0])
                    pending_block_ios = 0
                    pending_is_decl = False
                    decl_seen_kw = False
                else:
                    brace_stack.append([cur_ios, 0])
            else:
                brace_stack.append([cur_ios, 0])
            active[i] = brace_stack[-1][0]
        elif ch == "}":
            active[i] = cur_ios
            if len(brace_stack) > 1:
                _, promote = brace_stack.pop()
                if promote > 0:
                    brace_stack[-1][0] = max(brace_stack[-1][0], promote)
        else:
            active[i] = max(cur_ios, pending_block_ios) if (pending_is_decl and decl_seen_kw) else cur_ios
        i += 1

    return active


def audit_availability_guards(code: str) -> list[tuple[int, str, int, int]]:
    """Return list of (line_no, api_name, required_ios, active_ios) for unguarded iOS 18/26 APIs."""
    version_map = build_ios_version_map(code)
    violations: list[tuple[int, str, int, int]] = []
    for req_ios, api_name, pat in MONITORED_AVAILABILITY_APIS:
        for m in pat.finditer(code):
            eff = version_map[m.start()] if m.start() < len(version_map) else 17
            if eff < req_ios:
                line_no = code.count("\n", 0, m.start()) + 1
                violations.append((line_no, api_name, req_ios, eff))
    return violations


_TOOLBAR_VIS_RE = re.compile(r"\.\s*toolbarVisibility\s*\(")


def _find_paired_toolbar_else_spans(code: str) -> list[tuple[int, int]]:
    """Return (start, end) char spans of `else { ... }` blocks directly paired with iOS 18 `.toolbarVisibility(`."""
    spans: list[tuple[int, int]] = []
    n = len(code)
    for m in re.finditer(r"#available\s*\(\s*iOS\s+18", code):
        open_p = code.find("(", m.start())
        if open_p == -1:
            continue
        _, after_p = extract_paren_args(code, open_p)
        if _is_guard_availability(code, m.start()):
            em = re.match(r"[^;{]*\belse\s*\{", code[after_p:])
            if not em:
                continue
            else_open = after_p + em.end() - 1
            else_close = find_matching_brace(code, else_open)
            if else_close == -1:
                continue
            if _TOOLBAR_VIS_RE.search(code[else_close + 1 : min(n, else_close + 600)]):
                spans.append((else_open, else_close))
            continue
        bm = re.match(r"[^;{}]*\{", code[after_p:])
        if not bm:
            continue
        then_open = after_p + bm.end() - 1
        then_close = find_matching_brace(code, then_open)
        if then_close == -1:
            continue
        if not _TOOLBAR_VIS_RE.search(code[then_open + 1 : then_close]):
            continue
        em = re.match(r"\s*else\s*\{", code[then_close + 1 :])
        if not em:
            continue
        else_open = then_close + 1 + em.end() - 1
        else_close = find_matching_brace(code, else_open)
        if else_close != -1:
            spans.append((else_open, else_close))
    return spans


def audit_paired_ios17_fallbacks(code: str) -> list[tuple[int, str]]:
    """Flag unguarded legacy .toolbar(.hidden/.visible) per-site or .tabItem when not paired with iOS 18 API."""
    issues: list[tuple[int, str]] = []
    paired_toolbar_spans = _find_paired_toolbar_else_spans(code)
    for m in re.finditer(r"\.\s*toolbar\s*\(\s*\.(?:hidden|visible)\s*,\s*for\s*:", code):
        if not any(s <= m.start() <= e for s, e in paired_toolbar_spans):
            issues.append(
                (
                    code.count("\n", 0, m.start()) + 1,
                    "Unguarded .toolbar(.hidden/.visible, for:) without paired #available(iOS 18) .toolbarVisibility",
                )
            )
    has_i18_tab = bool(re.search(r"[@#]available\s*\(\s*iOS\s+18", code) and re.search(r"(?<![.\w])Tab\s*\(", code))
    if not has_i18_tab:
        for m in re.finditer(r"\.\s*tabItem\s*\{", code):
            issues.append((code.count("\n", 0, m.start()) + 1, "Unguarded .tabItem without #available(iOS 18) Tab(...)"))
    return issues


__all__ = [
    "check_explicit_inits",
    "build_ios_version_map",
    "audit_availability_guards",
    "audit_paired_ios17_fallbacks",
    "audit_swiftui_pro_rules",
    "extract_paren_args",
    "filter_sw_hits",
]
