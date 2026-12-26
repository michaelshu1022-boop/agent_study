from __future__ import annotations

import re
from typing import Iterable

from p1_p2_swift_lexer import SwiftLexResult


def extract_paren_args(code: str, open_idx: int) -> tuple[str, int]:
    """Return (inner_text, index_after_closing_paren) for balanced '(' at open_idx."""
    if open_idx < 0 or open_idx >= len(code) or code[open_idx] != "(":
        return "", open_idx
    depth = 0
    for i in range(open_idx, len(code)):
        ch = code[i]
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                return code[open_idx + 1 : i], i + 1
    return code[open_idx + 1 :], len(code)


_SIMPLE_SW_RULES: tuple[tuple[str, str, re.Pattern[str], str], ...] = (
    ("SW-01", "PROD_ALL", re.compile(r"\bimport\s+UIKit\b"), "Banned import UIKit"),
    ("SW-02", "PROD_ALL", re.compile(r"\bUIColor\b"), "Banned UIColor"),
    ("SW-03", "NO_LOTTIE", re.compile(r"\bimport\s+Lottie\b|\bLottie(?:View|AnimationView|Animation|Configuration)\b"), "Lottie leaked outside LottieMotionKit/"),
    ("SW-04", "NO_LOTTIE", re.compile(r"\bUIViewRepresentable\b"), "UIViewRepresentable outside LottieMotionKit/"),
    ("SW-05", "PROD_ALL", re.compile(r"\bAnyView\b"), "Banned AnyView"),
    ("SW-06", "PROD_ALL", re.compile(r"\bBinding\s*(?:<[^>]+>)?\s*\(\s*get\s*:"), "Banned Binding(get:set:) in SwiftUI code"),
    ("SW-07", "PROD_ALL", re.compile(r"\bString\s*\(\s*format\s*:"), "Banned String(format:)"),
    ("SW-08", "PROD_ALL", re.compile(r"\bDispatchQueue\b|\bThread\s*\.\s*sleep\b"), "Banned DispatchQueue/Thread.sleep"),
    ("SW-09", "PROD_ALL", re.compile(r"\bObservableObject\b|@(?:Published|StateObject|ObservedObject|EnvironmentObject)\b"), "Banned legacy Combine ObservableObject wrapper"),
    ("SW-10", "PROD_ALL", re.compile(r"\bNavigationView\b"), "Banned deprecated NavigationView"),
    ("SW-11", "PROD_ALL", re.compile(r"\bNavigationLink\s*\(\s*(?:[^)]*,\s*)?destination\s*:"), "Banned NavigationLink(destination:)"),
    ("SW-12", "PROD_ALL", re.compile(r"\.\s*foregroundColor\s*\("), "Banned deprecated .foregroundColor("),
    ("SW-13", "PROD_ALL", re.compile(r"\.\s*cornerRadius\s*\("), "Banned deprecated .cornerRadius("),
    ("SW-14", "PROD_ALL", re.compile(r"\.\s*caption2\b"), "Banned .caption2 typography"),
    ("SW-15", "PROD_ALL", re.compile(r"\bUIScreen\s*\.\s*main\b|\bUIDevice\s*\.\s*current\b"), "Banned UIScreen.main / UIDevice.current"),
    ("SW-16", "PROD_ALL", re.compile(r"\bUI(?:Impact|Notification|Selection)FeedbackGenerator\b"), "Banned UIKit haptic generator (use .sensoryFeedback)"),
    ("SW-17", "PROD_ALL", re.compile(r"\bPreviewProvider\b"), "Banned legacy PreviewProvider (use #Preview)"),
    ("SW-18", "PROD_ALL", re.compile(r"\.\s*repeatForever\s*\(|\bTimer\s*\.\s*(?:publish|scheduledTimer)\b"), "Banned idle-CPU .repeatForever / Timer"),
    ("SW-19", "PROD_ALL", re.compile(r"\.\s*padding\s*\(\s*\.bottom\s*,\s*34(?:\.0)?\s*\)"), "Banned hardcoded .padding(.bottom, 34)"),
    ("SW-20", "PROD_ALL", re.compile(r"\bTask\s*\.\s*sleep\s*\(\s*nanoseconds\s*:"), "Banned Task.sleep(nanoseconds:)"),
    ("SW-21", "PROD_ALL", re.compile(r"\bhorizontalSizeClass\s*!=\s*\.compact\b"), "Banned horizontalSizeClass != .compact (use == .regular)"),
    ("SW-22", "PROD_ALL", re.compile(r"\.\s*navigationBar(?:Leading|Trailing)\b|\.\s*accentColor\s*\("), "Banned deprecated navigationBarLeading/Trailing or .accentColor("),
    ("SW-23", "PROD_ALL", re.compile(r"\.\s*onChange\s*\(\s*of\s*:[^)]*\)\s*\{\s*[A-Za-z_]\w*\s+in\b"), "Banned 1-param .onChange(of:) { value in }"),
    ("SW-25", "PROD_ALL", re.compile(r"\bScrollView\s*\([^)]*showsIndicators\s*:\s*false"), "Banned ScrollView(showsIndicators: false)"),
    ("SW-26", "PROD_ALL", re.compile(r"\bText\s*\([^)]*\)\s*\+\s*Text\s*\("), "Banned Text() + Text() concatenation"),
    ("SW-27", "PROD_ALL", re.compile(r"\bDate\s*\(\s*\)"), "Banned Date() (use Date.now)"),
    ("SW-28", "PROD_ALL", re.compile(r"\btry!\s+|\bas!\s+|\bfatalError\s*\("), "Banned force-try / force-cast / fatalError"),
    ("SW-31", "PROD_ALL", re.compile(r"\bNSHomeDirectory\s*\(|\bimport\s+XCTest\b"), "Banned NSHomeDirectory() or XCTest in prod"),
)

_FONT_SYS_SIZE_RE = re.compile(r"(?:\bFont\s*)?\.\s*system\s*\(\s*size\s*:\s*([^,)]+)")


def _check_unscoped_animations(code: str) -> list[tuple[str, int, str]]:
    hits: list[tuple[str, int, str]] = []
    for m in re.finditer(r"\.\s*animation\s*\(", code):
        args, _ = extract_paren_args(code, m.end() - 1)
        if not re.search(r"\bvalue\s*:", args):
            hits.append(("SW-24", code.count("\n", 0, m.start()) + 1, "Unscoped .animation(...) missing value: parameter"))
    return hits


def _check_observable_mainactor(code: str) -> list[tuple[str, int, str]]:
    hits: list[tuple[str, int, str]] = []
    lines = code.splitlines()
    for idx, line in enumerate(lines):
        if "@Observable" in line:
            window = "\n".join(lines[max(0, idx - 2) : min(len(lines), idx + 4)])
            if "class " in window and ("@MainActor" not in window or "final class" not in window):
                hits.append(("SW-29", idx + 1, "@Observable class must be @MainActor final class"))
    return hits


def _check_variable_shape_foreach(code: str) -> list[tuple[str, int, str]]:
    hits: list[tuple[str, int, str]] = []
    for m in re.finditer(r"\bForEach\s*\(", code):
        _, after_paren = extract_paren_args(code, m.end() - 1)
        tail = code[after_paren:]
        cm = re.match(
            r"\s*\{(?:\s*(?:\([^)]*\)|[A-Za-z_]\w*(?:\s*,\s*[A-Za-z_]\w*)*)\s+in\b)?",
            tail,
        )
        if not cm:
            continue
        rest = tail[cm.end() : cm.end() + 80].lstrip()
        if re.match(r"(?:if|switch)\b", rest):
            hits.append(("SW-30", code.count("\n", 0, m.start()) + 1, "Variable-shape top-level if/switch directly inside ForEach"))
    return hits


def _directly_modifies_sf_symbol(code: str, match_start: int) -> bool:
    """Return True iff the .font(.system(size: ...)) directly chains onto an Image(systemName:) view."""
    win_start = max(0, match_start - 260)
    prefix = code[win_start:match_start]
    img_matches = list(re.finditer(r"\bImage\s*\(\s*systemName\s*:", prefix))
    if not img_matches:
        return False
    last_img = img_matches[-1]
    img_open_paren = win_start + prefix.find("(", last_img.start())
    _, after_img_paren = extract_paren_args(code, img_open_paren)
    if after_img_paren > match_start:
        return False
    chain = code[after_img_paren:match_start]
    top_chars: list[str] = []
    p_depth = 0
    last_open_idx = -1
    for i, ch in enumerate(chain):
        if ch == "(":
            p_depth += 1
            if p_depth == 1:
                last_open_idx = i
            top_chars.append(" ")
        elif ch == ")":
            if p_depth == 0:
                return False
            p_depth -= 1
            top_chars.append(" ")
        elif p_depth == 0:
            if ch in "{};":
                return False
            top_chars.append(ch)
    if p_depth != 1 or last_open_idx == -1 or chain[last_open_idx + 1 :].strip():
        return False
    top = "".join(top_chars)
    return bool(re.match(r"^(?:\s*\.\s*[A-Za-z_]\w*)*\s*\.\s*font\s*$", top))


def _check_fixed_font_sizes(src: str, code: str) -> list[tuple[str, int, str]]:
    del src
    hits: list[tuple[str, int, str]] = []
    for m in _FONT_SYS_SIZE_RE.finditer(code):
        arg = m.group(1).strip()
        line_no = code.count("\n", 0, m.start()) + 1
        is_numeric_literal = bool(re.match(r"^\d+(?:\.\d+)?$", arg))
        is_sf_symbol_icon = (not is_numeric_literal) and _directly_modifies_sf_symbol(code, m.start())
        if is_numeric_literal or not is_sf_symbol_icon:
            hits.append(("SW-32", line_no, f"Fixed Font.system(size: {arg}) breaks Dynamic Type"))
    return hits


def audit_swiftui_pro_rules(
    rel_path: str, src: str, lex: SwiftLexResult
) -> list[tuple[str, int, str]]:
    """Run SW-01..SW-32 rules on a production Swift file."""
    if rel_path.startswith("Tests/"):
        return []
    is_app_only = rel_path.startswith("AgentStudy/")
    is_lottie_kit = rel_path.startswith("AgentStudy/LottieMotionKit/")
    code = lex.code
    hits: list[tuple[str, int, str]] = []

    for rule_id, scope, pat, msg in _SIMPLE_SW_RULES:
        if scope == "APP_ONLY" and not is_app_only:
            continue
        if scope == "NO_LOTTIE" and is_lottie_kit:
            continue
        for m in pat.finditer(code):
            hits.append((rule_id, code.count("\n", 0, m.start()) + 1, msg))

    hits.extend(_check_unscoped_animations(code))
    if is_app_only:
        hits.extend(_check_observable_mainactor(code))
    hits.extend(_check_variable_shape_foreach(code))
    hits.extend(_check_fixed_font_sizes(src, code))
    return hits


def filter_sw_hits(
    hits: Iterable[tuple[str, str, int, str]], rule_ids: frozenset[str]
) -> list[str]:
    return [f"{rel}:{ln} [{rid}] {msg}" for rel, rid, ln, msg in hits if rid in rule_ids]
