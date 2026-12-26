from __future__ import annotations

from pathlib import Path
import re

from p1_p2_models import (
    BANNED_CHINESE_COPY,
    BANNED_MEDICAL_COPY_RE,
    BANNED_PLACEHOLDERS_RE,
    STALE_ROUND1_RE,
    WORLD08_DRIFT,
)
from p1_p2_swift_lexer import SwiftFileEntry, filter_entries, find_matching_brace

# ---------------------------------------------------------------------------
# Accessibility & Anti-AI-Slop Regexes
# ---------------------------------------------------------------------------

_ANIM_TRIGGER_RE = re.compile(
    r"\bwithAnimation\b|\.\s*animation\s*\(|\.\s*matchedGeometryEffect\s*\(|\.\s*rotation3DEffect\s*\("
)
_REDUCE_MOTION_RE = re.compile(
    r"\baccessibilityReduceMotion\b|\b(?:let|var)\s+reduceMotion\b|\breduceMotion\s*:\s*Bool\b"
)
_ON_TAP_GESTURE_RE = re.compile(r"\.\s*onTapGesture\b")
_PURE_BLACK_CODE_RE = re.compile(
    r"\bColor\s*\.\s*black\b|\bColor\s*\(\s*red\s*:\s*0(?:\.0)?\s*,\s*green\s*:\s*0(?:\.0)?\s*,\s*blue\s*:\s*0(?:\.0)?\b|0x000000\b",
    re.I,
)
_PURE_BLACK_STR_RE = re.compile(r"#000000\b", re.I)
_LEFT_BAR_RE = re.compile(
    r"\b(?:Rectangle|Capsule|RoundedRectangle)\s*\([^)]*\)(?:[^;{}]{0,140})\.\s*frame\s*\(\s*width\s*:\s*(?:3|4|5|6)(?:\.0)?\b",
    re.S,
)
_EMOJI_RE = re.compile(r"[\U0001F300-\U0001FAFF\u2600-\u27BF\uFE0F]")
_BANNED_FONT_RE = re.compile(r"\.\s*font\s*\(\s*(?:Font\s*)?\.\s*custom\s*\(", re.S)
_BANNED_FONT_NAME_RE = re.compile(r"\b(?:Inter|Roboto|Arial|Helvetica)\b", re.I)

_P0_HARDCODED_STREAK_RE = re.compile(r"\bstreakDays\s*(?::\s*Int\s*)?=\s*12\b")
_P0_HARDCODED_COMPLETED_RE = re.compile(r"\bcompletedChapters\s*(?::\s*Int\s*)?=\s*6\b")
_P0_MOD12_RE = re.compile(r"%\s*12\b")
_P0_VIEW_REF_RE = re.compile(r"\b(?:P0StageCanvasView|ChapterPreviewDetailView|chapterPreview)\b")
_P0_STALE_LABEL_RE = re.compile(r"(?:当前版本说明（P0|P0\s*底座)")
_HEART_PENALTY_RE = re.compile(r"\b(?:heartsRemaining|livesLeft|loseHeart|deductHeart)\b|扣心|失去生命")


def audit_reduce_motion(entries: dict[str, SwiftFileEntry], prefixes: tuple[str, ...] = ("AgentStudy/",)) -> list[str]:
    """A11Y-01: Animated View files must reference accessibilityReduceMotion / reduceMotion."""
    issues: list[str] = []
    for entry in filter_entries(entries, prefixes):
        if entry.lex is None:
            continue
        code = entry.lex.code
        if "struct " not in code or not re.search(r":\s*[^{]*\b(?:View|ViewModifier|ButtonStyle)\b", code):
            continue
        if _ANIM_TRIGGER_RE.search(code) and not _REDUCE_MOTION_RE.search(code):
            issues.append(f"{entry.rel_path}: uses animation without accessibilityReduceMotion / reduceMotion")
    return issues


def _button_modifier_tail(code: str, start: int, max_len: int = 260) -> str:
    """Slice modifier chain after a Button's closing '}' stopping at next top-level Button or unmatched '}'."""
    raw = code[start : start + max_len]
    depth = 0
    for i, ch in enumerate(raw):
        if ch == "{":
            depth += 1
        elif ch == "}":
            if depth == 0:
                return raw[:i]
            depth -= 1
        elif depth == 0 and ch == "B" and raw[i : i + 6] == "Button":
            prev_ok = i == 0 or not (raw[i - 1].isalnum() or raw[i - 1] == "_")
            next_ok = i + 6 >= len(raw) or not (raw[i + 6].isalnum() or raw[i + 6] == "_")
            if prev_ok and next_ok:
                return raw[:i]
    return raw


def audit_tap_targets_and_buttons(
    entries: dict[str, SwiftFileEntry], prefixes: tuple[str, ...]
) -> tuple[list[str], list[str]]:
    """A11Y-02: Return (on_tap_gesture_issues, icon_only_label_issues)."""
    tap_issues: list[str] = []
    icon_issues: list[str] = []
    for entry in filter_entries(entries, prefixes):
        if entry.lex is None or entry.src is None:
            continue
        code = entry.lex.code
        for m in _ON_TAP_GESTURE_RE.finditer(code):
            ln = code.count("\n", 0, m.start()) + 1
            tap_issues.append(f"{entry.rel_path}:{ln} uses .onTapGesture instead of native Button")
        # Detect Button { ... } label: { Image(...) } without Text/Label or accessibilityLabel (brace-matched)
        for m in re.finditer(r"\bButton\s*\{", code):
            act_close = find_matching_brace(code, m.end() - 1)
            if act_close == -1:
                continue
            lm = re.match(r"\s*label\s*:\s*\{", code[act_close + 1 :])
            if not lm:
                continue
            lbl_open = act_close + 1 + lm.end() - 1
            lbl_close = find_matching_brace(code, lbl_open)
            if lbl_close == -1:
                continue
            lbl_body = code[lbl_open + 1 : lbl_close]
            has_img = bool(re.search(r"\bImage\s*\(", lbl_body))
            has_text = bool(re.search(r"\bText\s*\(", lbl_body))
            has_label = bool(re.search(r"\bLabel\s*\(", lbl_body))
            if has_img and not has_text and not has_label:
                after = _button_modifier_tail(code, lbl_close + 1)
                if ".accessibilityLabel(" not in lbl_body and ".accessibilityLabel(" not in after:
                    ln = code.count("\n", 0, m.start()) + 1
                    icon_issues.append(
                        f"{entry.rel_path}:{ln} icon-only Button missing .accessibilityLabel("
                    )
    return tap_issues, icon_issues


def audit_anti_slop(
    entries: dict[str, SwiftFileEntry],
    prefixes: tuple[str, ...] = ("AgentStudy/", "AgentStudyWidget/"),
) -> dict[str, list[str]]:
    """SLOP-01..04: pure black, 4pt left bars, Emoji UI icons, banned web fonts."""
    out: dict[str, list[str]] = {
        "pure_black": [],
        "left_bar": [],
        "emoji_ui": [],
        "banned_font": [],
    }
    for entry in filter_entries(entries, prefixes):
        if entry.lex is None or entry.src is None:
            continue
        code = entry.lex.code
        src_lines = entry.src.splitlines()
        for m in _PURE_BLACK_CODE_RE.finditer(code):
            ln = code.count("\n", 0, m.start()) + 1
            out["pure_black"].append(f"{entry.rel_path}:{ln} pure black color token")
        for s in entry.lex.strings:
            if _PURE_BLACK_STR_RE.search(s.text):
                out["pure_black"].append(f"{entry.rel_path}:{s.start_line} #000000 literal")
            if _EMOJI_RE.search(s.text) and "BRIEFING.md" not in s.text:
                out["emoji_ui"].append(f"{entry.rel_path}:{s.start_line} Emoji in Swift literal: {s.text[:40]!r}")
            if _BANNED_FONT_NAME_RE.search(s.text):
                # Check 3-line window before s.start_line for multiline .font(.custom(\n "Inter", ...))
                win_start = max(0, s.start_line - 4)
                win_end = min(len(src_lines), s.start_line)
                window_txt = "\n".join(src_lines[win_start:win_end])
                if _BANNED_FONT_RE.search(window_txt):
                    out["banned_font"].append(f"{entry.rel_path}:{s.start_line} banned custom web font {s.text!r}")

        if entry.rel_path.startswith("AgentStudy/"):
            for m in _LEFT_BAR_RE.finditer(code):
                ln = code.count("\n", 0, m.start()) + 1
                out["left_bar"].append(f"{entry.rel_path}:{ln} banned 3-6pt vertical accent bar")
    return out


def audit_p0_retirement_and_hygiene(
    root: Path, entries: dict[str, SwiftFileEntry]
) -> dict[str, list[str]]:
    """COPY-01: Retired P0 files, zero hardcoded streak/completed/mod12/P0 labels."""
    res: dict[str, list[str]] = {
        "p0_files": [],
        "p0_refs": [],
        "hardcoded_counters": [],
        "mod12": [],
        "p0_copy": [],
    }
    for rel in ("AgentStudy/App/P0StageCanvasView.swift", "AgentStudy/App/ChapterPreviewDetailView.swift"):
        if (root / rel).exists():
            res["p0_files"].append(rel)

    for rel, entry in sorted(entries.items()):
        if entry.lex is None:
            continue
        code = entry.lex.code
        if _P0_VIEW_REF_RE.search(code):
            res["p0_refs"].append(f"{rel} references retired P0 view")
        if rel.startswith("AgentStudy/"):
            if _P0_HARDCODED_STREAK_RE.search(code):
                res["hardcoded_counters"].append(f"{rel} hardcodes streakDays = 12")
            if rel.endswith("WidgetSnapshotModels.swift") and _P0_HARDCODED_COMPLETED_RE.search(code):
                res["hardcoded_counters"].append(f"{rel} hardcodes completedChapters = 6")
            if rel.endswith("WidgetAppIntents.swift") or rel.startswith("AgentStudy/Models/") or rel.startswith("AgentStudy/Services/"):
                if _P0_MOD12_RE.search(code):
                    res["mod12"].append(f"{rel} contains hardcoded % 12")
            for s in entry.lex.strings:
                if _P0_STALE_LABEL_RE.search(s.text):
                    res["p0_copy"].append(f"{rel}:{s.start_line} stale P0 placeholder copy: {s.text[:40]!r}")
    return res


def audit_swift_copy_quality(
    entries: dict[str, SwiftFileEntry],
    prefixes: tuple[str, ...] = ("AgentStudy/", "AgentStudyWidget/"),
) -> list[str]:
    """COPY-02: Zero banned Chinese copy, placeholders, stale Round 1 counts, or World 08 drift."""
    issues: list[str] = []
    for entry in filter_entries(entries, prefixes):
        if entry.lex is None:
            continue
        for s in entry.lex.strings:
            for term in BANNED_CHINESE_COPY:
                if term in s.text:
                    issues.append(f"{entry.rel_path}:{s.start_line} banned copy '{term}'")
            m_med = BANNED_MEDICAL_COPY_RE.search(s.text)
            if m_med:
                issues.append(
                    f"{entry.rel_path}:{s.start_line} banned medical-ambiguity copy {m_med.group(0)!r} (use 复盘台/复盘)"
                )
            if BANNED_PLACEHOLDERS_RE.search(s.text) or re.search(r"\bmock\b", s.text, re.I):
                issues.append(f"{entry.rel_path}:{s.start_line} placeholder/mock literal: {s.text[:40]!r}")
            if STALE_ROUND1_RE.search(s.text):
                issues.append(f"{entry.rel_path}:{s.start_line} stale Round 1 count: {s.text[:40]!r}")
            if WORLD08_DRIFT in s.text:
                issues.append(f"{entry.rel_path}:{s.start_line} World 08 title drift '{WORLD08_DRIFT}'")
        for c in entry.lex.comments:
            if BANNED_PLACEHOLDERS_RE.search(c.text):
                issues.append(f"{entry.rel_path}:{c.line} placeholder marker in comment")
    return issues


def audit_heart_penalty_ban(
    entries: dict[str, SwiftFileEntry], prefixes: tuple[str, ...]
) -> list[str]:
    issues: list[str] = []
    for entry in filter_entries(entries, prefixes):
        if entry.lex is None:
            continue
        if _HEART_PENALTY_RE.search(entry.lex.code):
            issues.append(f"{entry.rel_path} contains heart/life deduction identifier")
        for s in entry.lex.strings:
            if re.search(r"扣心|失去生命", s.text):
                issues.append(f"{entry.rel_path}:{s.start_line} contains punitive heart copy")
    return issues


def audit_embedded_long_prose(
    entries: dict[str, SwiftFileEntry], prefixes: tuple[str, ...]
) -> list[str]:
    """Flag > 3-line (> 220 char) instructional Chinese prose multiline strings hardcoded in Swift."""
    issues: list[str] = []
    for entry in filter_entries(entries, prefixes):
        if entry.lex is None:
            continue
        for s in entry.lex.strings:
            if s.is_multiline and (s.end_line - s.start_line) >= 4 and len(s.text.strip()) > 240:
                if re.search(r"[\u4e00-\u9fff]{30,}", s.text):
                    issues.append(
                        f"{entry.rel_path}:{s.start_line}-{s.end_line} hardcoded long Chinese prose ({len(s.text)} chars)"
                    )
    return issues
