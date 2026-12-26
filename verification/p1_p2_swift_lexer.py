from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import re
from typing import Any

from models import SuiteCollector
from p1_p2_models import list_swift_files, read_cached_text, rel_posix


@dataclass(frozen=True)
class SwiftStringLiteral:
    start_line: int
    end_line: int
    text: str
    is_multiline: bool


@dataclass(frozen=True)
class SwiftComment:
    line: int
    text: str


@dataclass(frozen=True)
class SwiftLexError:
    line: int
    message: str


@dataclass(frozen=True)
class SwiftLexResult:
    code: str
    strings: tuple[SwiftStringLiteral, ...]
    comments: tuple[SwiftComment, ...]
    errors: tuple[SwiftLexError, ...]


@dataclass(frozen=True)
class SwiftFileEntry:
    rel_path: str
    abs_path: Path
    src: str | None
    read_error: str | None
    lex: SwiftLexResult | None
    line_count: int


def strip_swift_lexicals(src: str) -> SwiftLexResult:
    """Stack-based Swift lexer stripping comments/strings while preserving \\(...) interpolations.

    Guarantees len(result.code) == len(src) and identical '\\n' positions.
    """
    n = len(src)
    out: list[str] = []
    strings: list[SwiftStringLiteral] = []
    comments: list[SwiftComment] = []
    errors: list[SwiftLexError] = []
    # Stack frame: ["str", hashes, is_multiline, start_line, text_buf] or ["interp", paren_depth]
    stack: list[list[Any]] = []
    i = 0
    line = 1

    while i < n:
        mode = stack[-1][0] if stack else "code"
        ch = src[i]

        if mode in ("code", "interp"):
            # Line comment //
            if ch == "/" and i + 1 < n and src[i + 1] == "/":
                j = src.find("\n", i)
                if j == -1:
                    j = n
                comments.append(SwiftComment(line, src[i:j]))
                out.append(" " * (j - i))
                i = j
                continue

            # Nested block comment /* ... */
            if ch == "/" and i + 1 < n and src[i + 1] == "*":
                start_line = line
                depth = 1
                start_i = i
                out.append("  ")
                i += 2
                while i < n and depth > 0:
                    c = src[i]
                    if c == "/" and i + 1 < n and src[i + 1] == "*":
                        depth += 1
                        out.append("  ")
                        i += 2
                    elif c == "*" and i + 1 < n and src[i + 1] == "/":
                        depth -= 1
                        out.append("  ")
                        i += 2
                    elif c == "\n":
                        out.append("\n")
                        line += 1
                        i += 1
                    else:
                        out.append(" ")
                        i += 1
                comments.append(SwiftComment(start_line, src[start_i:i]))
                if depth > 0:
                    errors.append(SwiftLexError(start_line, "Unterminated block comment"))
                continue

            # Stray closing */
            if ch == "*" and i + 1 < n and src[i + 1] == "/":
                errors.append(SwiftLexError(line, "Stray closing block comment */"))
                out.append("  ")
                i += 2
                continue

            # String literal or extended raw string (#*)" / (#*)""" or extended regex #/.../#
            if ch in ("#", '"'):
                k = 0
                while i + k < n and src[i + k] == "#":
                    k += 1
                j = i + k
                if j < n and src[j] == '"':
                    if src[j : j + 3] == '"""':
                        out.append(" " * (k + 3))
                        stack.append(["str", k, True, line, []])
                        i = j + 3
                        continue
                    out.append(" " * (k + 1))
                    stack.append(["str", k, False, line, []])
                    i = j + 1
                    continue
                if k >= 1 and j < n and src[j] == "/":
                    closer = "/" + ("#" * k)
                    end_pos = src.find(closer, j + 1)
                    if end_pos != -1:
                        seg = src[i : end_pos + len(closer)]
                        for sc in seg:
                            if sc == "\n":
                                out.append("\n")
                                line += 1
                            else:
                                out.append(" ")
                        i = end_pos + len(closer)
                        continue

            if mode == "interp":
                if ch == "(":
                    stack[-1][1] += 1
                elif ch == ")":
                    stack[-1][1] -= 1
                    out.append(")")
                    i += 1
                    if stack[-1][1] == 0:
                        stack.pop()
                    continue

            out.append(ch)
            if ch == "\n":
                line += 1
            i += 1
            continue

        # mode == "str"
        frame = stack[-1]
        hashes: int = frame[1]
        is_multi: bool = frame[2]
        start_line = frame[3]
        buf: list[str] = frame[4]

        # Escape or interpolation: \ + '#'*hashes
        if ch == "\\" and src[i + 1 : i + 1 + hashes] == "#" * hashes:
            nxt = i + 1 + hashes
            if nxt < n and src[nxt] == "(":
                out.append(" " * (1 + hashes) + "(")
                stack.append(["interp", 1])
                i = nxt + 1
                continue
            if nxt < n:
                esc = src[nxt]
                buf.append(src[i : nxt + 1])
                if esc == "\n":
                    out.append(" " * (1 + hashes) + "\n")
                    line += 1
                else:
                    out.append(" " * (2 + hashes))
                i = nxt + 1
                continue

        # Closing delimiter
        if is_multi and src[i : i + 3] == '"""' and src[i + 3 : i + 3 + hashes] == "#" * hashes:
            out.append(" " * (3 + hashes))
            strings.append(SwiftStringLiteral(start_line, line, "".join(buf), True))
            stack.pop()
            i += 3 + hashes
            continue

        if (not is_multi) and ch == '"' and src[i + 1 : i + 1 + hashes] == "#" * hashes:
            out.append(" " * (1 + hashes))
            strings.append(SwiftStringLiteral(start_line, line, "".join(buf), False))
            stack.pop()
            i += 1 + hashes
            continue

        if (not is_multi) and ch == "\n":
            errors.append(SwiftLexError(start_line, "Unterminated single-line string literal"))
            strings.append(SwiftStringLiteral(start_line, line, "".join(buf), False))
            stack.pop()
            out.append("\n")
            line += 1
            i += 1
            continue

        buf.append(ch)
        if ch == "\n":
            out.append("\n")
            line += 1
        else:
            out.append(" ")
        i += 1

    while stack:
        top = stack.pop()
        if top[0] == "str":
            errors.append(SwiftLexError(top[3], "Unterminated string literal at EOF"))
        else:
            errors.append(SwiftLexError(line, "Unterminated string interpolation at EOF"))

    return SwiftLexResult("".join(out), tuple(strings), tuple(comments), tuple(errors))


def check_balanced_delimiters(code: str) -> str | None:
    """Verify balanced (), [], {} delimiters on lexed Swift code."""
    pairs = {"(": ")", "[": "]", "{": "}"}
    closers = {")": "(", "]": "[", "}": "{"}
    stack: list[tuple[str, int, int]] = []
    line = 1
    col = 0
    for ch in code:
        if ch == "\n":
            line += 1
            col = 0
            continue
        col += 1
        if ch in pairs:
            stack.append((ch, line, col))
        elif ch in closers:
            if not stack:
                return f"Unexpected closing '{ch}' at line {line}:{col}"
            open_ch, oline, ocol = stack.pop()
            if open_ch != closers[ch]:
                return (
                    f"Mismatched delimiter '{ch}' at line {line}:{col} "
                    f"(expected '{pairs[open_ch]}' for '{open_ch}' from line {oline}:{ocol})"
                )
    if stack:
        open_ch, oline, ocol = stack[-1]
        return f"Unclosed delimiter '{open_ch}' opened at line {oline}:{ocol}"
    return None


def find_matching_brace(code: str, open_idx: int) -> int:
    """Return index of '}' matching '{' at open_idx, or -1 if unmatched."""
    if open_idx < 0 or open_idx >= len(code) or code[open_idx] != "{":
        return -1
    depth = 0
    for i in range(open_idx, len(code)):
        ch = code[i]
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return i
    return -1


def extract_direct_body_text(body: str) -> str:
    """Replace nested '{ ... }' blocks inside a type/extension body with spaces (preserving '\\n')."""
    out: list[str] = []
    depth = 0
    for ch in body:
        if ch == "{":
            depth += 1
            out.append(" ")
        elif ch == "}":
            if depth > 0:
                depth -= 1
            out.append(" ")
        elif depth == 0:
            out.append(ch)
        else:
            out.append("\n" if ch == "\n" else " ")
    return "".join(out)


_VIEW_BODY_RE = re.compile(
    r"\b(?:var\s+body\s*:\s*some\s+View|func\s+body\s*\([^)]*\)\s*->\s*some\s+View)\b"
)


def measure_view_bodies(code: str) -> list[tuple[int, int, int]]:
    """Return list of (start_line, end_line, line_span) for each SwiftUI View/ViewModifier body."""
    results: list[tuple[int, int, int]] = []
    for m in _VIEW_BODY_RE.finditer(code):
        open_idx = code.find("{", m.end())
        if open_idx == -1:
            continue
        close_idx = find_matching_brace(code, open_idx)
        if close_idx == -1:
            continue
        start_line = code.count("\n", 0, m.start()) + 1
        end_line = code.count("\n", 0, close_idx) + 1
        results.append((start_line, end_line, end_line - start_line + 1))
    return results


def get_swift_entries(collector: SuiteCollector) -> dict[str, SwiftFileEntry]:
    """Load and lex all .swift files under AgentStudy/, AgentStudyWidget/, and Tests/ (cached)."""
    cached = collector.cache.get("_swift_entries")
    if cached is not None:
        return cached
    entries: dict[str, SwiftFileEntry] = {}
    for p in list_swift_files(collector.root):
        rel = rel_posix(p, collector.root)
        src, err = read_cached_text(collector, p)
        if src is None:
            entries[rel] = SwiftFileEntry(rel, p, None, err, None, 0)
        else:
            lex = strip_swift_lexicals(src)
            entries[rel] = SwiftFileEntry(rel, p, src, None, lex, len(src.splitlines()))
    collector.cache["_swift_entries"] = entries
    return entries


def filter_entries(
    entries: dict[str, SwiftFileEntry],
    prefixes: tuple[str, ...],
    exclude_prefixes: tuple[str, ...] = (),
) -> list[SwiftFileEntry]:
    result: list[SwiftFileEntry] = []
    for rel, entry in sorted(entries.items()):
        if any(rel.startswith(p) for p in prefixes) and not any(
            rel.startswith(ep) for ep in exclude_prefixes
        ):
            result.append(entry)
    return result
