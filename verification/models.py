from __future__ import annotations

from dataclasses import dataclass
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from typing import Any, Callable, Sequence

VERIFICATION_DIR = Path(__file__).resolve().parent


@dataclass(frozen=True)
class CheckResult:
    id: str
    tier: int
    feature: str
    title: str
    passed: bool
    detail: str


@dataclass(frozen=True)
class FrontmatterData:
    valid: bool
    fields: dict[str, Any]
    body: str
    total_lines: int
    frontmatter_lines: int
    error: str = ""


def fm_str(fm: FrontmatterData, key: str) -> str | None:
    """Return stripped scalar string field or None if missing or non-string (dict/list)."""
    val = fm.fields.get(key)
    return val.strip() if isinstance(val, str) else None


class SuiteCollector:
    """Exception-safe check collector and per-run workspace cache."""

    def __init__(self, root: Path) -> None:
        try:
            self.root = root.resolve()
        except OSError:
            self.root = root
        self.results: list[CheckResult] = []
        self.cache: dict[str, Any] = {}
        self._swift_script_help_cache: dict[Path, str] = {}

    def check(
        self,
        check_id: str,
        tier: int,
        feature: str,
        title: str,
        fn: Callable[[], tuple[bool, str]],
    ) -> None:
        try:
            passed, detail = fn()
        except Exception as exc:
            passed = False
            detail = f"Unhandled {type(exc).__name__}: {exc}"
        self.results.append(
            CheckResult(
                id=check_id,
                tier=tier,
                feature=feature,
                title=title,
                passed=bool(passed),
                detail=str(detail),
            )
        )


def read_utf8_strict(path: Path) -> tuple[str | None, str | None]:
    """Read a UTF-8 text file strictly, catching PermissionError/OSError, NUL bytes, or U+FFFD."""
    try:
        if not path.is_file():
            return None, f"Missing required file: {path}"
        raw = path.read_bytes()
    except OSError as exc:
        return None, f"OS error reading {path}: {exc}"
    if b"\x00" in raw:
        return None, f"Binary NUL byte detected in {path}"
    try:
        text = raw.decode("utf-8", errors="strict")
    except UnicodeDecodeError as exc:
        return None, f"Invalid UTF-8 encoding in {path}: {exc}"
    if "\ufffd" in text:
        return None, f"Unicode replacement char U+FFFD found in {path}"
    return text, None


_TOP_KEY_RE = re.compile(r"^([A-Za-z0-9_-]+)\s*:\s*(.*)$")
_SUB_KEY_RE = re.compile(r"^\s{2,}([A-Za-z0-9_-]+)\s*:\s*(.*)$")
_ATX_HEADING_RE = re.compile(r"^#{1,6}\s+\S")


def _strip_unquoted_yaml_comment(val: str) -> str:
    return re.sub(r"(?:^|\s+)#.*$", "", val).strip()


def _strip_quotes(val: str) -> str:
    val = val.strip()
    if val and val[0] in ('"', "'"):
        end_q = _find_closing_quote(val, val[0], 1)
        if end_q != -1 and (not val[end_q + 1 :].strip() or val[end_q + 1 :].strip().startswith("#")):
            return _unescape_quoted(val[1:end_q], val[0])
    return _strip_unquoted_yaml_comment(val)


def _find_closing_quote(s: str, quote_ch: str, start_idx: int = 0) -> int:
    idx = start_idx
    n = len(s)
    while idx < n:
        ch = s[idx]
        if quote_ch == '"' and ch == "\\":
            idx += 2
            continue
        if quote_ch == "'" and ch == "'" and idx + 1 < n and s[idx + 1] == "'":
            idx += 2
            continue
        if ch == quote_ch:
            return idx
        idx += 1
    return -1


def _unescape_quoted(inner: str, quote_ch: str) -> str:
    if quote_ch == "'":
        return inner.replace("''", "'")
    return re.sub(r'\\(["\\/bfnrt])', lambda m: {"n": "\n", "t": "\t", "r": "\r"}.get(m.group(1), m.group(1)), inner)


def parse_skill_frontmatter(path: Path) -> FrontmatterData:
    """Pure-stdlib YAML frontmatter parser supporting quoted/block scalars, nested maps, and ATX guard."""
    text, err = read_utf8_strict(path)
    if text is None:
        return FrontmatterData(False, {}, "", 0, 0, err or "Read error")

    if text.startswith("\ufeff"):
        text = text[1:]
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return FrontmatterData(
            False, {}, text, len(lines), 0, "Missing opening --- YAML frontmatter delimiter"
        )

    close_idx = -1
    for idx in range(1, len(lines)):
        if lines[idx].strip() == "---":
            close_idx = idx
            break
    if close_idx == -1:
        return FrontmatterData(
            False, {}, text, len(lines), 0, "Missing closing --- YAML frontmatter delimiter"
        )

    fields: dict[str, Any] = {}
    fm_lines = lines[1:close_idx]
    body_str = "\n".join(lines[close_idx + 1 :])
    saw_blank_after_key = False
    i = 0
    while i < len(fm_lines):
        raw_line = fm_lines[i]
        stripped = raw_line.strip()
        if not stripped:
            if fields:
                saw_blank_after_key = True
            i += 1
            continue
        if stripped.startswith("#"):
            if fields and _ATX_HEADING_RE.match(raw_line):
                has_later_key = any(
                    _TOP_KEY_RE.match(ln)
                    for ln in fm_lines[i + 1 :]
                    if ln.strip() and not ln.strip().startswith("#")
                )
                has_later_blank = any(not ln.strip() for ln in fm_lines[i + 1 :])
                body_has_heading = bool(re.search(r"^#{1,6}\s+\S", body_str, re.M))
                if not has_later_key and (
                    saw_blank_after_key or has_later_blank or not body_has_heading
                ):
                    return FrontmatterData(
                        False,
                        fields,
                        body_str,
                        len(lines),
                        close_idx + 1,
                        f"Unclosed YAML frontmatter before Markdown heading at line {i + 2}: {raw_line!r}",
                    )
            i += 1
            continue
        m = _TOP_KEY_RE.match(raw_line)
        if not m:
            return FrontmatterData(
                False,
                fields,
                body_str,
                len(lines),
                close_idx + 1,
                f"Malformed YAML frontmatter line {i + 2}: {raw_line!r}",
            )
        key, rest = m.group(1), m.group(2).strip()
        if rest.startswith("#"):
            rest = ""
        block_hdr = re.sub(r"\s+#.*$", "", rest) if rest and rest[0] in (">", "|") else rest
        saw_blank_after_key = False
        i += 1

        if block_hdr in (">", ">-", ">+", "|", "|-", "|+"):
            block_chunks: list[str] = []
            while i < len(fm_lines):
                nxt = fm_lines[i]
                if nxt.startswith((" ", "\t")) or not nxt.strip():
                    block_chunks.append(nxt.strip())
                    i += 1
                else:
                    break
            joiner = " " if block_hdr.startswith(">") else "\n"
            fields[key] = joiner.join(c for c in block_chunks if c).strip()
        elif rest == "":
            sub_lines: list[str] = []
            while i < len(fm_lines):
                nxt = fm_lines[i]
                if nxt.startswith((" ", "\t")):
                    sub_lines.append(nxt)
                    i += 1
                elif not nxt.strip():
                    i += 1
                else:
                    break
            sub_map: dict[str, str] = {}
            all_subkeys = bool(sub_lines)
            for sl in sub_lines:
                sm = _SUB_KEY_RE.match(sl)
                if sm:
                    sub_map[sm.group(1)] = _strip_quotes(sm.group(2))
                else:
                    all_subkeys = False
            if all_subkeys and sub_map:
                fields[key] = sub_map
            elif sub_lines:
                fields[key] = [
                    _strip_quotes(s.strip()[2:]) if s.strip().startswith("- ") else s.strip()
                    for s in sub_lines
                    if s.strip()
                ]
            else:
                fields[key] = ""
        elif rest[0] in ('"', "'"):
            q = rest[0]
            end_q = _find_closing_quote(rest, q, 1)
            if end_q != -1:
                trailing = rest[end_q + 1 :].strip()
                if trailing and not trailing.startswith("#"):
                    return FrontmatterData(
                        False, fields, body_str, len(lines), close_idx + 1,
                        f"Malformed trailing characters after quoted YAML value for {key!r}",
                    )
                fields[key] = _unescape_quoted(rest[1:end_q], q).strip()
            else:
                q_parts = [rest[1:].strip()]
                closed = False
                while i < len(fm_lines):
                    nxt = fm_lines[i]
                    i += 1
                    pos = _find_closing_quote(nxt, q, 0)
                    if pos != -1:
                        trailing = nxt[pos + 1 :].strip()
                        if trailing and not trailing.startswith("#"):
                            return FrontmatterData(
                                False, fields, body_str, len(lines), close_idx + 1,
                                f"Malformed trailing characters after multiline quoted value for {key!r}",
                            )
                        q_parts.append(nxt[:pos].strip())
                        closed = True
                        break
                    q_parts.append(nxt.strip())
                if not closed:
                    return FrontmatterData(
                        False, fields, body_str, len(lines), close_idx + 1,
                        f"Unterminated quoted YAML scalar for {key!r}",
                    )
                joined = " ".join(p for p in q_parts if p)
                fields[key] = _unescape_quoted(joined, q).strip()
        else:
            parts = [_strip_unquoted_yaml_comment(rest)]
            while i < len(fm_lines):
                nxt = fm_lines[i]
                if nxt.startswith(("  ", "\t")) and not _SUB_KEY_RE.match(nxt):
                    if not nxt.strip().startswith("#"):
                        parts.append(_strip_unquoted_yaml_comment(nxt.strip()))
                    i += 1
                else:
                    break
            fields[key] = " ".join(p for p in parts if p).strip()

    return FrontmatterData(True, fields, body_str, len(lines), close_idx + 1, "")


def has_cli_flag(help_text: str, flag: str) -> bool:
    """Match CLI option declarations in --help usage/options without matching prose mentions."""
    esc = re.escape(flag)
    return bool(re.search(rf"(?:\[{esc}\b|^\s*{esc}\b|,\s*{esc}\b)", help_text, re.M))


def get_swift_script_help(collector: SuiteCollector, script_path: Path) -> str:
    cached = collector._swift_script_help_cache.get(script_path)
    if cached is not None:
        return cached
    env = {**os.environ, "PYTHONDONTWRITEBYTECODE": "1"}
    proc = subprocess.run(
        [sys.executable, "-B", str(script_path), "--help"],
        capture_output=True,
        text=True,
        env=env,
        timeout=10,
        check=False,
    )
    help_text = (proc.stdout or "") + "\n" + (proc.stderr or "")
    collector._swift_script_help_cache[script_path] = help_text
    return help_text


def invoke_check_swift_sizes(
    collector: SuiteCollector,
    script_path: Path,
    target_root: Path,
    extra_args: Sequence[str] = (),
    extra_env: dict[str, str] | None = None,
) -> subprocess.CompletedProcess[str]:
    """Flag-adaptive runner for check_swift_sizes.py (--repo-root or --root + cwd) with -B."""
    help_text = get_swift_script_help(collector, script_path)
    cmd = [sys.executable, "-B", str(script_path)]
    if has_cli_flag(help_text, "--repo-root"):
        cmd.extend(["--repo-root", str(target_root)])
    elif has_cli_flag(help_text, "--root"):
        cmd.extend(["--root", str(target_root)])
    cmd.extend(extra_args)
    env = {**os.environ, "PYTHONDONTWRITEBYTECODE": "1"}
    if extra_env:
        env.update(extra_env)
    return subprocess.run(
        cmd,
        cwd=str(target_root),
        capture_output=True,
        text=True,
        env=env,
        timeout=15,
        check=False,
    )


def build_synthetic_swift_source(line_count: int, struct_name: str = "ProbeView") -> str:
    """Create a realistic valid SwiftUI source string of exact line_count lines (>= 6)."""
    count = max(6, line_count)
    header = [
        "import SwiftUI",
        "",
        f"struct {struct_name}: View {{",
    ]
    footer = [
        '    var body: some View { Text("AgentStudy Probe") }',
        "}",
    ]
    filler_count = count - len(header) - len(footer)
    filler = [f"    // Line {idx + 1}: micro-lesson layout helper" for idx in range(filler_count)]
    return "\n".join(header + filler + footer) + "\n"


def probe_swift_size_in_tempdir(
    collector: SuiteCollector,
    script_path: Path,
    files: dict[str, int],
    extra_args: Sequence[str] = (),
    init_git: bool = False,
    extra_env: dict[str, str] | None = None,
    tmp_parent: Path | None = None,
    committed_files: dict[str, int] | None = None,
) -> subprocess.CompletedProcess[str]:
    """Materialize synthetic Swift files under a PID-scoped TemporaryDirectory and run script."""
    prefix = f"agent_study_swift_probe_{os.getpid()}_"
    dir_arg = str(tmp_parent) if tmp_parent is not None else None
    with tempfile.TemporaryDirectory(prefix=prefix, dir=dir_arg) as tmp_dir:
        tmp_root = Path(tmp_dir)
        if init_git:
            for g_args in (
                ["init", "-q"],
                ["config", "user.email", "probe@local"],
                ["config", "user.name", "probe"],
            ):
                subprocess.run(
                    ["git", "-C", str(tmp_root), *g_args],
                    capture_output=True, text=True, timeout=10, check=False,
                )
            if committed_files:
                for idx, (rel_path, lines_n) in enumerate(committed_files.items()):
                    cpath = tmp_root / rel_path
                    cpath.parent.mkdir(parents=True, exist_ok=True)
                    cpath.write_text(build_synthetic_swift_source(lines_n, f"BaseView{idx}"), encoding="utf-8")
                subprocess.run(["git", "-C", str(tmp_root), "add", "."], capture_output=True, text=True, timeout=10, check=False)
                subprocess.run(["git", "-C", str(tmp_root), "commit", "-q", "-m", "base"], capture_output=True, text=True, timeout=10, check=False)
            else:
                subprocess.run(
                    ["git", "-C", str(tmp_root), "commit", "--allow-empty", "-q", "-m", "init"],
                    capture_output=True, text=True, timeout=10, check=False,
                )
        for idx, (rel_path, lines_n) in enumerate(files.items()):
            fpath = tmp_root / rel_path
            fpath.parent.mkdir(parents=True, exist_ok=True)
            fpath.write_text(
                build_synthetic_swift_source(lines_n, f"ProbeView{idx}"),
                encoding="utf-8",
            )
        return invoke_check_swift_sizes(
            collector,
            script_path,
            tmp_root,
            extra_args=extra_args,
            extra_env=extra_env,
        )
