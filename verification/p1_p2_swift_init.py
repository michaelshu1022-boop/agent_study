from __future__ import annotations

import re

from p1_p2_swift_lexer import extract_direct_body_text, find_matching_brace
from p1_p2_swift_rules import extract_paren_args

# ---------------------------------------------------------------------------
# Explicit init( checker (Exact Swift 6 memberwise-init compiler rule)
# ---------------------------------------------------------------------------

_EXT_HEADER_RE = re.compile(
    r"(?:(?P<ext_vis>\b(?:public|internal|private|fileprivate|package)\b)\s+)?"
    r"\bextension\s+(?P<name>[A-Za-z_]\w*)[^{]*\{",
    re.S,
)

_STRUCT_DECL_RE = re.compile(
    r"(?:(?P<vis>\b(?:public|internal|private|fileprivate|package)\b)\s+)?"
    r"\bstruct\s+(?P<name>[A-Za-z_]\w*)"
)

_INIT_DECL_RE = re.compile(
    r"(?:(?P<ivis>\b(?:public|internal|private|fileprivate|package)\b)\s+)?"
    r"\binit\s*(?:<[^>]*>)?\s*[?!]?\s*\("
)

_WRAPPERS = r"(?:State|Environment|ScaledMetric|Namespace|FocusState|AppStorage|SceneStorage|GestureState)"
_WRAPPER_NAME_RE = re.compile(rf"@{_WRAPPERS}\b")
_PROP_DECL_RE = re.compile(
    r"^(?P<prefix>[^\n;]*?)\b(?P<kw>let|var)\s+(?P<pname>[A-Za-z_]\w*)\s*:\s*(?P<rest>[^\n;]+)",
    re.M,
)


def _iter_struct_headers(code: str) -> list[tuple[int, str | None, str, str, int]]:
    """Yield (start_idx, vis, name, conformances, open_brace_idx) supporting constrained generics <Content: View>."""
    n = len(code)
    found: list[tuple[int, str | None, str, str, int]] = []
    for m in _STRUCT_DECL_RE.finditer(code):
        pos = m.end()
        while pos < n and code[pos].isspace():
            pos += 1
        if pos < n and code[pos] == "<":
            depth = 0
            while pos < n:
                ch = code[pos]
                if ch == "<":
                    depth += 1
                elif ch == ">":
                    depth -= 1
                    if depth == 0:
                        pos += 1
                        break
                elif ch in "{};":
                    pos = n
                    break
                pos += 1
            while pos < n and code[pos].isspace():
                pos += 1
        if pos >= n or code[pos] != ":":
            continue
        conf_start = pos + 1
        brace_idx = code.find("{", conf_start)
        if brace_idx == -1:
            continue
        conf = code[conf_start:brace_idx]
        if ";" in conf:
            continue
        found.append((m.start(), m.group("vis"), m.group("name"), conf, brace_idx))
    return found


def _has_private_wrapper(direct: str) -> bool:
    """Detect private/fileprivate SwiftUI property wrappers including nested parens in arguments."""
    n = len(direct)
    for m in _WRAPPER_NAME_RE.finditer(direct):
        pos = m.end()
        while pos < n and direct[pos].isspace():
            pos += 1
        if pos < n and direct[pos] == "(":
            _, pos = extract_paren_args(direct, pos)
            while pos < n and direct[pos].isspace():
                pos += 1
        if re.match(r"(?:private|fileprivate)\s+var\b", direct[pos:]):
            return True
        before = direct[max(0, m.start() - 32) : m.start()]
        if re.search(r"\b(?:private|fileprivate)\s*$", before) and re.match(r"var\b", direct[pos:]):
            return True
    return False


def _collapse_nested_braces(body: str) -> str:
    """Replace nested '{...}' blocks with '{...}' spaces while preserving line breaks."""
    out: list[str] = []
    depth = 0
    for ch in body:
        if ch == "{":
            out.append("{" if depth == 0 else " ")
            depth += 1
        elif ch == "}":
            depth = max(0, depth - 1)
            out.append("}" if depth == 0 else " ")
        elif depth == 0:
            out.append(ch)
        else:
            out.append("\n" if ch == "\n" else " ")
    return "".join(out)


def _has_stored_non_defaulted_prop(body_collapsed: str) -> bool:
    """Detect stored non-defaulted let/var/@Binding properties inside a View struct body."""
    lines = body_collapsed.splitlines()
    for idx, raw_line in enumerate(lines):
        if not raw_line.strip():
            continue
        stmts = raw_line.split(";")
        prev_line = lines[idx - 1].strip() if idx > 0 else ""
        next_line = lines[idx + 1].strip() if idx + 1 < len(lines) else ""
        for s_idx, stmt in enumerate(stmts):
            if not stmt.strip():
                continue
            m = _PROP_DECL_RE.match(stmt)
            if not m:
                continue
            prefix = m.group("prefix")
            rest = m.group("rest").strip()
            if re.search(r"\b(?:static|class|case|func|init|typealias|guard|if|for|while)\b", prefix):
                continue
            prev_ctx = prev_line if (s_idx == 0 and not re.search(r"\b(?:var|let)\b", prev_line)) else ""
            if _WRAPPER_NAME_RE.search(f"{prev_ctx} {prefix}"):
                continue
            stmt_next = next_line if s_idx == len(stmts) - 1 else ""
            if "{" in rest or stmt_next.startswith("{"):
                continue
            if "=" in rest:
                continue
            return True
    return False


def check_explicit_inits(code: str) -> list[tuple[int, str]]:
    """Flag View/ViewModifier/ButtonStyle structs (incl. private/fileprivate) that lose synthesized init."""
    ext_inits: dict[str, tuple[bool, bool, bool]] = {}
    for m in _EXT_HEADER_RE.finditer(code):
        close_idx = find_matching_brace(code, m.end() - 1)
        if close_idx == -1:
            continue
        ext_vis = m.group("ext_vis")
        name = m.group("name")
        direct = extract_direct_body_text(code[m.end() : close_idx])
        has_fp, has_np, has_pub = ext_inits.get(name, (False, False, False))
        for im in _INIT_DECL_RE.finditer(direct):
            ivis = im.group("ivis")
            if ivis != "private":
                has_fp = True
            if ivis not in ("private", "fileprivate") and ext_vis not in ("private", "fileprivate"):
                has_np = True
            if ivis == "public" or (ext_vis == "public" and ivis is None):
                has_pub = True
        ext_inits[name] = (has_fp, has_np, has_pub)

    violations: list[tuple[int, str]] = []
    for start_idx, vis, name, conf, brace_idx in _iter_struct_headers(code):
        conf_head = re.split(r"\bwhere\b", conf, maxsplit=1)[0]
        if not re.search(r"\b(?:View|ViewModifier|ButtonStyle)\b", conf_head):
            continue
        close_idx = find_matching_brace(code, brace_idx)
        if close_idx == -1:
            continue
        inner = code[brace_idx + 1 : close_idx]
        direct = extract_direct_body_text(inner)
        if not _has_private_wrapper(direct):
            continue

        collapsed = _collapse_nested_braces(inner)
        if vis != "public" and not _has_stored_non_defaulted_prop(collapsed):
            continue

        has_fp, has_np, has_pub = ext_inits.get(name, (False, False, False))
        for im in _INIT_DECL_RE.finditer(direct):
            ivis = im.group("ivis")
            if ivis != "private":
                has_fp = True
            if ivis not in ("private", "fileprivate"):
                has_np = True
            if ivis == "public":
                has_pub = True

        line_no = code.count("\n", 0, start_idx) + 1
        if vis == "public" and not has_pub:
            violations.append(
                (line_no, f"public struct {name} declares private wrapper without explicit public init(")
            )
        elif vis in ("private", "fileprivate") and not has_fp:
            violations.append(
                (line_no, f"{vis} struct {name} declares private wrapper + stored params without explicit init(")
            )
        elif vis not in ("public", "private", "fileprivate") and not has_np:
            violations.append(
                (line_no, f"struct {name} declares private wrapper + stored params without explicit init(")
            )
    return violations
