#!/usr/bin/env python3
"""Read-only Swift file-size and growth guardrail checker for AgentStudy.

Supports two modes:
  1. Default scan / inventory mode:
     Scans configured Swift target directories (default: AgentStudy,
     AgentStudyWidget, Sources, Packages, Tests), summarizes line-count bands,
     and enforces greenfield soft/hard/freeze limits ([PASS] <= soft-limit,
     [WARN] <= hard-limit, [FAIL] > hard-limit or >= freeze-threshold).
  2. Diff mode (--diff):
     Inspects modified and newly added .swift files (staged, unstaged, and
     untracked vs HEAD) and enforces greenfield file-size and oversized-growth
     guardrails. Cleanly falls back to evaluating all scanned .swift files as
     new files when run outside a git repository or before the initial commit.

When 0 scan directories or 0 .swift files exist (e.g., Round 1 design-only
baseline), both modes print a [PASS] summary and exit 0.

Standard-library Python 3 only. Never modifies any workspace files.
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import os
from pathlib import Path
import subprocess
import sys

DEFAULT_SCAN_DIRS: tuple[str, ...] = (
    "AgentStudy",
    "AgentStudyWidget",
    "Sources",
    "Packages",
    "Tests",
)
SCAN_DIRS: tuple[str, ...] = DEFAULT_SCAN_DIRS

_STOP_ANCESTOR_DIRS: frozenset[str] = frozenset(
    {
        "/",
        "/home",
        "/Users",
        "/tmp",
        "/var",
        "/private",
        "/private/tmp",
    }
)


@dataclass(frozen=True)
class FileSizeInfo:
    rel_path: str
    lines: int


@dataclass(frozen=True)
class DiffFileChange:
    rel_path: str
    status: str  # "A", "M", "R", "C", "U" (untracked)
    old_path: str | None
    head_lines: int | None
    current_lines: int
    added_lines: int
    deleted_lines: int


def count_lines_bytes(data: bytes) -> int:
    """Count lines consistently across LF/CRLF, non-UTF8 bytes, and missing trailing newline."""
    if not data:
        return 0
    text = data.decode("utf-8", errors="replace")
    return len(text.splitlines())


def count_lines_file(path: Path) -> int:
    return count_lines_bytes(path.read_bytes())


def _safe_is_dir(path: Path) -> bool:
    try:
        return path.is_dir()
    except OSError:
        return False


def _safe_exists(path: Path) -> bool:
    try:
        return path.exists()
    except OSError:
        return False


def _safe_is_absolute_token(tok: str) -> bool:
    try:
        return Path(tok).expanduser().is_absolute()
    except (RuntimeError, OSError):
        return False


def detect_skill_workspace_root(script_path: Path | None = None) -> Path | None:
    """Return workspace root when located at <root>/.agents/skills/<skill>/scripts/<file>.py."""
    try:
        resolved = (script_path or Path(__file__)).resolve()
    except OSError:
        return None
    parents = resolved.parents
    if (
        len(parents) >= 5
        and parents[0].name == "scripts"
        and parents[2].name == "skills"
        and parents[3].name == ".agents"
    ):
        return parents[4]
    return None


def _bounded_ancestors(start: Path) -> list[Path]:
    chain: list[Path] = []
    for candidate in (start, *start.parents):
        if candidate.as_posix() in _STOP_ANCESTOR_DIRS:
            break
        chain.append(candidate)
    return chain


def _extract_raw_scan_tokens(raw_scan_dirs: list[list[str]] | None) -> list[str]:
    if raw_scan_dirs is None:
        return list(DEFAULT_SCAN_DIRS)
    tokens: list[str] = []
    for group in raw_scan_dirs:
        for piece in group:
            for item in piece.split(","):
                stripped = item.strip()
                if stripped:
                    tokens.append(stripped)
    return tokens


def _is_spm_subpackage_candidate(
    candidate: Path,
    ancestor_chain: list[Path],
    named_hints: list[str],
) -> bool:
    """Return True if candidate is a SwiftPM sub-package inside <workspace>/Packages/<Pkg>."""
    if (
        _safe_exists(candidate / ".git")
        or _safe_is_dir(candidate / ".agents")
        or _safe_is_dir(candidate / "AgentStudy")
        or _safe_is_dir(candidate / "AgentStudyWidget")
    ):
        return False
    parent = candidate.parent
    if parent.name != "Packages":
        return False
    workspace = parent.parent
    if workspace not in ancestor_chain:
        return False
    return (
        any(_safe_is_dir(workspace / d) for d in named_hints)
        or _safe_exists(workspace / ".git")
        or _safe_is_dir(workspace / ".agents")
    )


def detect_repo_root(
    explicit_root: str | None,
    hint_scan_tokens: list[str] | None = None,
) -> Path:
    """Resolve target workspace root deterministically across CWD and skill location.

    Resolution order when --repo-root / --root is omitted:
      1. If '--scan-dirs .' was explicitly requested, use current working directory.
      2. Bound CWD ancestor walk at skill workspace root when CWD is inside it,
         then return the nearest matching workspace (stepping past SwiftPM
         sub-packages under Packages/<Pkg> to their enclosing workspace, while
         never letting an outer ancestor .git hijack a nested workspace).
      3. If running from <workspace>/.agents/skills/<skill>/scripts/check_swift_sizes.py,
         use <workspace> (Path(__file__).resolve().parents[4]).
      4. Walk bounded ancestors of script directory for named scan directories,
         else fall back to CWD.
    """
    if explicit_root is not None:
        return Path(explicit_root).expanduser().resolve()

    tokens = hint_scan_tokens if hint_scan_tokens is not None else list(DEFAULT_SCAN_DIRS)
    cwd = Path.cwd().resolve()
    os.stat(f"{cwd}/.")

    if any(tok in (".", "./") for tok in tokens):
        return cwd

    named_hints = [
        tok.strip().strip("/")
        for tok in tokens
        if tok.strip() not in ("", ".", "./") and not _safe_is_absolute_token(tok)
    ]

    skill_root = detect_skill_workspace_root()
    cwd_chain = _bounded_ancestors(cwd)
    if (
        skill_root is not None
        and _safe_is_dir(skill_root)
        and cwd.is_relative_to(skill_root)
    ):
        truncated: list[Path] = []
        for candidate in cwd_chain:
            truncated.append(candidate)
            if candidate == skill_root:
                break
        cwd_chain = truncated

    try:
        home_dir: Path | None = Path.home().resolve()
    except (RuntimeError, OSError):
        home_dir = None

    for candidate in cwd_chain:
        if named_hints and any(_safe_is_dir(candidate / d) for d in named_hints):
            if _is_spm_subpackage_candidate(candidate, cwd_chain, named_hints):
                continue
            return candidate
        if _safe_exists(candidate / ".git") or (
            candidate != home_dir and _safe_is_dir(candidate / ".agents")
        ):
            return candidate

    if skill_root is not None and _safe_is_dir(skill_root):
        return skill_root

    script_chain = _bounded_ancestors(Path(__file__).resolve().parent)
    if named_hints:
        for candidate in script_chain:
            if any(_safe_is_dir(candidate / d) for d in named_hints):
                if _is_spm_subpackage_candidate(candidate, script_chain, named_hints):
                    continue
                return candidate

    return cwd


def normalize_scan_dirs(
    raw_scan_dirs: list[list[str]] | None,
    repo_root: Path,
) -> tuple[str, ...]:
    """Validate, deduplicate, and normalize scan directory entries relative to repo_root."""
    if raw_scan_dirs is None:
        return DEFAULT_SCAN_DIRS

    tokens = _extract_raw_scan_tokens(raw_scan_dirs)
    if not tokens:
        raise ValueError("--scan-dirs must include at least one directory name")

    normalized: list[str] = []
    seen: set[str] = set()
    for token in tokens:
        expanded = Path(token).expanduser()
        if expanded.is_absolute():
            resolved = expanded.resolve()
            if not resolved.is_relative_to(repo_root):
                raise ValueError(
                    f"--scan-dirs entry {token!r} is outside repo root {repo_root}"
                )
            rel_posix = resolved.relative_to(repo_root).as_posix()
            norm = "." if rel_posix in ("", ".") else rel_posix
        else:
            raw_parts = token.replace("\\", "/").split("/")
            if ".." in raw_parts:
                raise ValueError(
                    f"--scan-dirs entry {token!r} must not traverse above repo root"
                )
            cleaned_parts = [seg for seg in raw_parts if seg and seg != "."]
            norm = "/".join(cleaned_parts) if cleaned_parts else "."

        if norm not in seen:
            seen.add(norm)
            normalized.append(norm)

    return tuple(normalized)


def is_target_swift(rel_posix: str, scan_dirs: tuple[str, ...]) -> bool:
    if not rel_posix.endswith(".swift"):
        return False
    parts = rel_posix.split("/")
    if ".git" in parts:
        return False
    for scan_dir in scan_dirs:
        if scan_dir == ".":
            return True
        if rel_posix.startswith(f"{scan_dir}/"):
            return True
    return False


def _rel_display(path: Path, repo_root: Path) -> str:
    try:
        rel = path.relative_to(repo_root).as_posix()
        return "." if rel == "" else rel
    except ValueError:
        pass
    try:
        rel = path.resolve().relative_to(repo_root).as_posix()
        return "." if rel == "" else rel
    except (OSError, ValueError):
        return str(path)


def _is_safe_regular_swift_file(path: Path, repo_root: Path) -> bool:
    """Reject symlinks, directories, missing files, and any path resolving outside repo_root."""
    try:
        if path.is_symlink() or not path.is_file():
            return False
        resolved = path.resolve()
        return resolved.is_relative_to(repo_root)
    except PermissionError as exc:
        rel = _rel_display(path, repo_root)
        raise RuntimeError(f"cannot access Swift file {rel}: {exc}") from exc
    except OSError:
        return False


def scan_inventory(repo_root: Path, scan_dirs: tuple[str, ...]) -> list[FileSizeInfo]:
    """Scan all non-symlink .swift files inside scan_dirs under repo_root."""
    results: list[FileSizeInfo] = []
    seen_rel: set[str] = set()

    def _on_walk_error(err: OSError) -> None:
        if isinstance(err, FileNotFoundError):
            return
        err_name = getattr(err, "filename", None)
        rel_err = (
            _rel_display(Path(err_name), repo_root) if err_name else str(repo_root)
        )
        raise RuntimeError(f"cannot scan directory {rel_err}: {err}") from err

    for scan_dir in scan_dirs:
        base = repo_root if scan_dir == "." else (repo_root / scan_dir)
        try:
            if scan_dir != "." and base.is_symlink():
                continue
            if not base.is_dir():
                continue
            if not base.resolve().is_relative_to(repo_root):
                continue
        except PermissionError as exc:
            raise RuntimeError(
                f"cannot scan directory {scan_dir}: {exc}"
            ) from exc
        except OSError:
            continue

        for dirpath, dirnames, filenames in os.walk(
            base, topdown=True, followlinks=False, onerror=_on_walk_error
        ):
            cur_dir = Path(dirpath)
            rel_cur = _rel_display(cur_dir, repo_root)
            try:
                os.stat(f"{cur_dir}/.")
            except PermissionError as exc:
                raise RuntimeError(
                    f"cannot scan directory {rel_cur}: {exc}"
                ) from exc
            except FileNotFoundError:
                dirnames[:] = []
                continue
            if not os.access(cur_dir, os.R_OK | os.X_OK):
                raise RuntimeError(
                    f"cannot scan directory {rel_cur}: Permission denied"
                )

            kept_dirs: list[str] = []
            for d in sorted(dirnames):
                if d == ".git":
                    continue
                child_dir = cur_dir / d
                try:
                    if child_dir.is_symlink():
                        continue
                except PermissionError as exc:
                    rel_d = _rel_display(child_dir, repo_root)
                    raise RuntimeError(
                        f"cannot scan directory {rel_d}: {exc}"
                    ) from exc
                except OSError:
                    continue
                kept_dirs.append(d)
            dirnames[:] = kept_dirs

            for fname in sorted(filenames):
                if not fname.endswith(".swift"):
                    continue
                swift_path = cur_dir / fname
                if not _is_safe_regular_swift_file(swift_path, repo_root):
                    continue
                try:
                    rel = swift_path.relative_to(repo_root).as_posix()
                except ValueError:
                    continue
                if rel in seen_rel or not is_target_swift(rel, scan_dirs):
                    continue
                try:
                    lines = count_lines_file(swift_path)
                except FileNotFoundError:
                    continue
                except OSError as exc:
                    raise RuntimeError(
                        f"cannot read Swift file {rel}: {exc}"
                    ) from exc
                seen_rel.add(rel)
                results.append(FileSizeInfo(rel_path=rel, lines=lines))

    results.sort(key=lambda item: (-item.lines, item.rel_path))
    return results


def run_git(repo_root: Path, args: list[str]) -> subprocess.CompletedProcess[bytes]:
    try:
        return subprocess.run(
            ["git", "-C", str(repo_root), *args],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=False,
        )
    except OSError as exc:
        return subprocess.CompletedProcess(
            args=["git", "-C", str(repo_root), *args],
            returncode=127,
            stdout=b"",
            stderr=str(exc).encode("utf-8", errors="replace"),
        )


def is_git_repo_root(repo_root: Path) -> bool:
    """Return True iff repo_root itself is the top-level of a git working tree."""
    proc = run_git(repo_root, ["rev-parse", "--show-toplevel"])
    if proc.returncode != 0:
        return False
    raw_top = proc.stdout.decode("utf-8", errors="surrogateescape").strip()
    if not raw_top:
        return False
    try:
        return Path(raw_top).resolve() == repo_root.resolve()
    except OSError:
        return False


def git_has_head(repo_root: Path) -> bool:
    proc = run_git(repo_root, ["rev-parse", "--verify", "--quiet", "HEAD"])
    return proc.returncode == 0


def git_head_line_count(repo_root: Path, rel_posix: str) -> int | None:
    proc = run_git(repo_root, ["show", f"HEAD:{rel_posix}"])
    if proc.returncode != 0:
        return None
    return count_lines_bytes(proc.stdout)


def parse_name_status_z(raw: bytes) -> list[tuple[str, str, str | None]]:
    """Parse `git diff --name-status -z -M` output into (status_code, path, old_path_or_none)."""
    tokens = [
        tok.decode("utf-8", errors="surrogateescape") for tok in raw.split(b"\x00")
    ]
    entries: list[tuple[str, str, str | None]] = []
    idx = 0
    n = len(tokens)
    while idx < n:
        status_tok = tokens[idx]
        if not status_tok:
            idx += 1
            continue
        code = status_tok[0]
        if code in ("R", "C"):
            if idx + 2 >= n:
                break
            old_path = tokens[idx + 1]
            new_path = tokens[idx + 2]
            entries.append((code, new_path, old_path))
            idx += 3
        else:
            if idx + 1 >= n:
                break
            path = tokens[idx + 1]
            entries.append((code, path, None))
            idx += 2
    return entries


def parse_numstat_z(raw: bytes) -> dict[str, tuple[int, int]]:
    """Parse `git diff --numstat -z -M` output into {new_path: (added, deleted)}."""
    tokens = [
        tok.decode("utf-8", errors="surrogateescape") for tok in raw.split(b"\x00")
    ]
    stats: dict[str, tuple[int, int]] = {}
    idx = 0
    n = len(tokens)
    while idx < n:
        entry = tokens[idx]
        if not entry:
            idx += 1
            continue
        parts = entry.split("\t", 2)
        if len(parts) < 3:
            idx += 1
            continue
        added_str, deleted_str, path_field = parts
        added = int(added_str) if added_str.isdigit() else 0
        deleted = int(deleted_str) if deleted_str.isdigit() else 0
        if path_field == "":
            if idx + 2 >= n:
                break
            new_path = tokens[idx + 2]
            stats[new_path] = (added, deleted)
            idx += 3
        else:
            stats[path_field] = (added, deleted)
            idx += 1
    return stats


def _existing_scan_dirs(repo_root: Path, scan_dirs: tuple[str, ...]) -> list[str]:
    existing: list[str] = []
    for d in scan_dirs:
        if d == ".":
            existing.append(".")
            continue
        candidate = repo_root / d
        try:
            if (
                not candidate.is_symlink()
                and candidate.is_dir()
                and candidate.resolve().is_relative_to(repo_root)
            ):
                existing.append(d)
        except PermissionError as exc:
            raise RuntimeError(f"cannot scan directory {d}: {exc}") from exc
        except OSError:
            continue
    return existing


def _all_inventory_as_new_changes(
    inventory: list[FileSizeInfo],
) -> list[DiffFileChange]:
    changes = [
        DiffFileChange(
            rel_path=item.rel_path,
            status="A",
            old_path=None,
            head_lines=None,
            current_lines=item.lines,
            added_lines=item.lines,
            deleted_lines=0,
        )
        for item in inventory
    ]
    changes.sort(key=lambda c: c.rel_path)
    return changes


def collect_diff_changes(
    repo_root: Path,
    scan_dirs: tuple[str, ...],
) -> tuple[list[DiffFileChange], str]:
    """Collect .swift changes to evaluate in --diff mode.

    Returns (changes, mode_label) where mode_label is one of:
      - "git-head"
      - "unborn-head-fallback"
      - "non-git-fallback"
    """
    if not is_git_repo_root(repo_root):
        return (
            _all_inventory_as_new_changes(scan_inventory(repo_root, scan_dirs)),
            "non-git-fallback",
        )

    if not git_has_head(repo_root):
        return (
            _all_inventory_as_new_changes(scan_inventory(repo_root, scan_dirs)),
            "unborn-head-fallback",
        )

    existing_dirs = _existing_scan_dirs(repo_root, scan_dirs)
    if not existing_dirs:
        return ([], "git-head")

    changes_by_path: dict[str, DiffFileChange] = {}

    ns_proc = run_git(
        repo_root,
        ["diff", "--name-status", "-z", "-M", "HEAD", "--", *existing_dirs],
    )
    if ns_proc.returncode != 0:
        err = ns_proc.stderr.decode("utf-8", errors="replace").strip()
        raise RuntimeError(f"git diff --name-status failed: {err}")

    num_proc = run_git(
        repo_root,
        ["diff", "--numstat", "-z", "-M", "HEAD", "--", *existing_dirs],
    )
    if num_proc.returncode != 0:
        err = num_proc.stderr.decode("utf-8", errors="replace").strip()
        raise RuntimeError(f"git diff --numstat failed: {err}")

    numstats = parse_numstat_z(num_proc.stdout)
    for status_code, rel_path, old_path in parse_name_status_z(ns_proc.stdout):
        if status_code == "D":
            continue
        if not is_target_swift(rel_path, scan_dirs):
            continue
        full_path = repo_root / rel_path
        if not _is_safe_regular_swift_file(full_path, repo_root):
            continue

        try:
            current_lines = count_lines_file(full_path)
        except FileNotFoundError:
            continue
        except OSError as exc:
            raise RuntimeError(f"cannot read Swift file {rel_path}: {exc}") from exc
        if status_code == "A":
            head_lines = None
        elif status_code == "R" and old_path is not None:
            if is_target_swift(old_path, scan_dirs):
                head_lines = git_head_line_count(repo_root, old_path)
            else:
                head_lines = None
        elif status_code == "C":
            head_lines = None
        else:
            head_lines = git_head_line_count(repo_root, rel_path)

        added, deleted = numstats.get(
            rel_path, (current_lines if head_lines is None else 0, 0)
        )
        changes_by_path[rel_path] = DiffFileChange(
            rel_path=rel_path,
            status=status_code,
            old_path=old_path,
            head_lines=head_lines,
            current_lines=current_lines,
            added_lines=added,
            deleted_lines=deleted,
        )

    untracked_proc = run_git(
        repo_root,
        ["ls-files", "--others", "--exclude-standard", "-z", "--", *existing_dirs],
    )
    if untracked_proc.returncode != 0:
        err = untracked_proc.stderr.decode("utf-8", errors="replace").strip()
        raise RuntimeError(f"git ls-files failed: {err}")

    for raw_path in untracked_proc.stdout.split(b"\x00"):
        if not raw_path:
            continue
        rel_path = raw_path.decode("utf-8", errors="surrogateescape")
        if not is_target_swift(rel_path, scan_dirs) or rel_path in changes_by_path:
            continue
        full_path = repo_root / rel_path
        if not _is_safe_regular_swift_file(full_path, repo_root):
            continue
        try:
            current_lines = count_lines_file(full_path)
        except FileNotFoundError:
            continue
        except OSError as exc:
            raise RuntimeError(f"cannot read Swift file {rel_path}: {exc}") from exc
        changes_by_path[rel_path] = DiffFileChange(
            rel_path=rel_path,
            status="U",
            old_path=None,
            head_lines=None,
            current_lines=current_lines,
            added_lines=current_lines,
            deleted_lines=0,
        )

    return ([changes_by_path[k] for k in sorted(changes_by_path)], "git-head")


def run_inventory_mode(
    repo_root: Path,
    scan_dirs: tuple[str, ...],
    soft_limit: int,
    hard_limit: int,
    freeze_threshold: int,
    top_n: int,
    strict_all: bool,
) -> int:
    try:
        existing_dirs = _existing_scan_dirs(repo_root, scan_dirs)
        files = scan_inventory(repo_root, scan_dirs)
    except RuntimeError as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        return 1

    effective_hard = min(hard_limit, freeze_threshold - 1)

    ok_files = [
        f for f in files if f.lines <= soft_limit and f.lines < freeze_threshold
    ]
    warn_files = [
        f
        for f in files
        if soft_limit < f.lines <= effective_hard and f.lines < freeze_threshold
    ]
    hard_exceeded_files = [f for f in files if hard_limit < f.lines < freeze_threshold]
    oversized_files = [f for f in files if f.lines >= freeze_threshold]
    failing_files = [
        f for f in files if f.lines > hard_limit or f.lines >= freeze_threshold
    ]
    total_lines = sum(f.lines for f in files)

    print("Swift File Size Inventory & Greenfield Guardrail")
    print(f"  {'Repo root':<24}: {repo_root}")
    print(f"  {'Configured scan dirs':<24}: {', '.join(scan_dirs)}")
    print(
        f"  {'Existing scan dirs':<24}: "
        f"{', '.join(existing_dirs) if existing_dirs else '(none)'}"
    )
    print(
        f"  {'Thresholds':<24}: "
        f"soft={soft_limit}L, hard={hard_limit}L, freeze>={freeze_threshold}L"
        + (" (--strict-all)" if strict_all else "")
    )
    print(f"  {'Total Swift':<24}: {len(files)} files ({total_lines:,} lines)")

    if not files:
        print(
            "\n[PASS] 0 Swift files found (design-only / pre-implementation baseline)."
        )
        return 0

    print(f"  {f'OK (<={soft_limit}L)':<24}: {len(ok_files)}")
    if effective_hard > soft_limit:
        print(
            f"  {f'Warn ({soft_limit + 1}-{effective_hard}L)':<24}: {len(warn_files)}"
        )
    if freeze_threshold > hard_limit + 1:
        print(
            f"  {f'Hard Viol. ({hard_limit + 1}-{freeze_threshold - 1}L)':<24}: "
            f"{len(hard_exceeded_files)}"
        )
    print(f"  {f'Oversized (>={freeze_threshold}L)':<24}: {len(oversized_files)}")

    if oversized_files:
        shown = oversized_files if top_n <= 0 else oversized_files[:top_n]
        header = (
            f"\nTop {len(shown)} Oversized Freeze Files (>={freeze_threshold}L):"
            if top_n > 0 and len(oversized_files) > len(shown)
            else f"\nOversized Freeze Files (>={freeze_threshold}L):"
        )
        print(header)
        for item in shown:
            print(
                f"  [FAIL] {item.lines:>5}L  {item.rel_path} "
                f"(meets or exceeds freeze threshold {freeze_threshold}L)"
            )
        remaining = len(oversized_files) - len(shown)
        if remaining > 0:
            print(
                f"  ... and {remaining} more oversized file(s) (pass --top 0 to list all)"
            )

    if hard_exceeded_files:
        print(f"\nHard Limit Violations ({hard_limit + 1}-{freeze_threshold - 1}L):")
        for item in hard_exceeded_files:
            print(
                f"  [FAIL] {item.lines:>5}L  {item.rel_path} "
                f"(exceeds hard limit {hard_limit}L)"
            )

    if warn_files:
        print(f"\nSoft Limit Watch Files ({soft_limit + 1}-{effective_hard}L):")
        for item in warn_files:
            print(
                f"  [WARN] {item.lines:>5}L  {item.rel_path} "
                f"(exceeds soft limit {soft_limit}L; hard cap {hard_limit}L)"
            )

    if failing_files:
        print(
            f"\n[FAIL] Swift size guardrail failed: {len(failing_files)} file(s) "
            f"exceed greenfield cap (hard>{hard_limit}L, freeze>={freeze_threshold}L), "
            f"{len(warn_files)} warning(s), {len(ok_files)} OK."
        )
        print(
            "       -> Split oversized files into focused single-role sibling .swift "
            "files (target 150-400L) and move static curriculum prose/quizzes to JSON."
        )
        return 1

    if warn_files:
        print(
            f"\n[WARN] Swift size guardrail passed with {len(warn_files)} warning(s): "
            f"{len(warn_files)} file(s) exceed soft limit ({soft_limit}L), "
            f"0 exceed hard limit ({hard_limit}L)."
        )
        return 0

    print(
        f"\n[PASS] Swift size guardrail passed: all {len(files)} file(s) within "
        f"{soft_limit}L soft limit."
    )
    return 0


def run_diff_mode(
    repo_root: Path,
    scan_dirs: tuple[str, ...],
    soft_limit: int,
    hard_limit: int,
    freeze_threshold: int,
    max_oversized_growth: int,
    max_oversized_added: int,
    strict_all: bool,
) -> int:
    try:
        changes, mode_label = collect_diff_changes(repo_root, scan_dirs)
        inventory = scan_inventory(repo_root, scan_dirs)
    except RuntimeError as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        return 1

    print("Swift File Size & Growth Guardrail (--diff)")
    print(f"  Repo root: {repo_root}")
    print(f"  Scan dirs: {', '.join(scan_dirs)} (mode: {mode_label})")
    print(
        f"  Limits: soft={soft_limit}L, hard={hard_limit}L, "
        f"freeze>={freeze_threshold}L, oversized max net=+{max_oversized_growth}L, "
        f"max added without shrink={max_oversized_added}L"
        + (" (--strict-all)" if strict_all else "")
    )

    if not inventory and not changes:
        print(
            "\n[PASS] 0 Swift files found (design-only / pre-implementation baseline)."
        )
        return 0

    failures = 0
    warnings = 0
    passes = 0

    if not changes:
        print("\n[PASS] 0 modified or newly added Swift files vs HEAD.")
    else:
        print("")
        for ch in changes:
            is_new = ch.head_lines is None
            if is_new:
                tag = "NEW(untracked)" if ch.status == "U" else "NEW"
                if ch.current_lines >= freeze_threshold:
                    failures += 1
                    print(
                        f"[FAIL] {ch.rel_path} [{tag}] {ch.current_lines}L "
                        f"(meets or exceeds freeze threshold {freeze_threshold}L; "
                        f"hard cap {hard_limit}L)"
                    )
                    print(
                        "       -> Split this new file into focused single-role "
                        f"sibling .swift files (target 150-400L, hard cap {hard_limit}L) "
                        "and keep static curriculum content in bundled JSON."
                    )
                elif ch.current_lines > hard_limit:
                    failures += 1
                    print(
                        f"[FAIL] {ch.rel_path} [{tag}] {ch.current_lines}L "
                        f"(exceeds hard limit {hard_limit}L)"
                    )
                    print(
                        "       -> Split this new file into focused single-role "
                        f"sibling .swift files (target 150-400L, hard cap {hard_limit}L) "
                        "and keep static curriculum content in bundled JSON."
                    )
                elif ch.current_lines > soft_limit:
                    warnings += 1
                    print(
                        f"[WARN] {ch.rel_path} [{tag}] {ch.current_lines}L "
                        f"(exceeds soft limit {soft_limit}L; hard cap {hard_limit}L)"
                    )
                    print(
                        "       -> Consider extracting subviews, state stores, or "
                        "engines into a sibling .swift file before it grows further."
                    )
                else:
                    passes += 1
                    print(f"[PASS] {ch.rel_path} [{tag}] {ch.current_lines}L")
                continue

            assert ch.head_lines is not None
            net = ch.current_lines - ch.head_lines
            net_str = f"{net:+d}L"
            delta_detail = (
                f"{ch.head_lines}L -> {ch.current_lines}L "
                f"(net {net_str}, +{ch.added_lines}/-{ch.deleted_lines})"
            )
            rename_note = f" (renamed from {ch.old_path})" if ch.old_path else ""

            if ch.head_lines >= freeze_threshold:
                reasons: list[str] = []
                if net > max_oversized_growth:
                    reasons.append(
                        f"net growth {net_str} exceeds +{max_oversized_growth}L limit"
                    )
                if ch.added_lines > max_oversized_added and net >= 0:
                    reasons.append(
                        f"+{ch.added_lines} added lines exceeds {max_oversized_added}L "
                        "without shrinking overall size"
                    )
                if reasons:
                    failures += 1
                    print(
                        f"[FAIL] {ch.rel_path}{rename_note} [OVERSIZED] "
                        f"{delta_detail} — " + "; ".join(reasons)
                    )
                    print(
                        "       -> Extract new types, subviews, or engines into a "
                        "focused sibling .swift file and leave only minimal wiring here."
                    )
                else:
                    passes += 1
                    print(
                        f"[PASS] {ch.rel_path}{rename_note} [OVERSIZED] {delta_detail}"
                    )
            elif ch.current_lines >= freeze_threshold:
                failures += 1
                zone = (
                    "HARD_EXCEEDED"
                    if ch.head_lines > hard_limit
                    else ("WATCH" if ch.head_lines > soft_limit else "OK")
                )
                print(
                    f"[FAIL] {ch.rel_path}{rename_note} [{zone}->OVERSIZED] "
                    f"{delta_detail} — crossed {freeze_threshold}L freeze threshold"
                )
                print(
                    "       -> Extract subviews, state, or engines into a sibling "
                    ".swift file; greenfield policy forbids creating >= "
                    f"{freeze_threshold}L monoliths."
                )
            elif ch.current_lines > hard_limit:
                failures += 1
                zone = (
                    "HARD_EXCEEDED"
                    if ch.head_lines > hard_limit
                    else ("WATCH" if ch.head_lines > soft_limit else "OK")
                )
                print(
                    f"[FAIL] {ch.rel_path}{rename_note} [{zone}->HARD_EXCEEDED] "
                    f"{delta_detail} — exceeded {hard_limit}L hard limit"
                )
                print(
                    "       -> Extract cohesive sibling .swift files (target 150-400L) "
                    f"so this file stays at or below {hard_limit}L."
                )
            elif ch.current_lines > soft_limit:
                warnings += 1
                print(
                    f"[WARN] {ch.rel_path}{rename_note} [WATCH] {delta_detail} "
                    f"(exceeds soft limit {soft_limit}L; hard cap {hard_limit}L)"
                )
            else:
                passes += 1
                print(f"[PASS] {ch.rel_path}{rename_note} [OK] {delta_detail}")

    if strict_all:
        strict_violations = [
            f for f in inventory if f.lines > hard_limit or f.lines >= freeze_threshold
        ]
        if strict_violations:
            failures += len(strict_violations)
            print(
                f"\n[FAIL] --strict-all enabled: {len(strict_violations)} file(s) in "
                f"repository exceed greenfield cap (hard>{hard_limit}L, "
                f"freeze>={freeze_threshold}L):"
            )
            for item in strict_violations:
                print(f"  {item.lines:>5}L  {item.rel_path}")

    print("")
    if failures > 0:
        print(
            f"[FAIL] Swift size guardrail failed: {failures} failure(s), "
            f"{warnings} warning(s), {passes} pass(es)."
        )
        return 1
    if warnings > 0:
        print(
            f"[WARN] Swift size guardrail passed with {warnings} warning(s), "
            f"{passes} pass(es)."
        )
        return 0
    print(
        f"[PASS] Swift size guardrail passed: {passes} file(s) checked, "
        "0 failures, 0 warnings."
    )
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description=(
            "Read-only Swift file-size inventory and diff growth guardrail for "
            "AgentStudy (AgentStudy, AgentStudyWidget, Sources, Packages, Tests)."
        )
    )
    parser.add_argument(
        "--repo-root",
        "--root",
        dest="repo_root",
        default=None,
        help=(
            "Workspace/repository root path (default: auto-detected from CWD "
            "scan dirs or skill parent workspace)."
        ),
    )
    parser.add_argument(
        "--scan-dirs",
        "--scan-dir",
        dest="scan_dirs",
        action="append",
        nargs="+",
        default=None,
        help=(
            "Comma- or space-separated relative directories to scan (use '.' to "
            "scan repo-root directly). Default: "
            + ", ".join(DEFAULT_SCAN_DIRS)
        ),
    )
    parser.add_argument(
        "--diff",
        action="store_true",
        help=(
            "Check staged, unstaged, and untracked .swift changes against HEAD "
            "(falls back to evaluating all scanned .swift files if non-git or no HEAD)."
        ),
    )
    parser.add_argument(
        "--soft-limit",
        type=int,
        default=500,
        help="Soft line limit for OK zone upper bound (default: 500; >soft = [WARN]).",
    )
    parser.add_argument(
        "--hard-limit",
        type=int,
        default=650,
        help="Hard line limit for Swift files (default: 650; >hard = [FAIL]).",
    )
    parser.add_argument(
        "--freeze-threshold",
        type=int,
        default=800,
        help="Line count threshold for Oversized Freeze zone (default: 800).",
    )
    parser.add_argument(
        "--max-oversized-growth",
        type=int,
        default=60,
        help="Max allowed net line growth on a pre-existing >=freeze file in --diff (default: 60).",
    )
    parser.add_argument(
        "--max-oversized-added",
        type=int,
        default=80,
        help=(
            "Max allowed added lines on a pre-existing >=freeze file without "
            "shrinking overall line count in --diff (default: 80)."
        ),
    )
    parser.add_argument(
        "--top",
        type=int,
        default=15,
        help="Number of top oversized files to list in default mode; 0 = all (default: 15).",
    )
    parser.add_argument(
        "--strict-all",
        action="store_true",
        help=(
            "Fail (exit 1) if any file in the scanned workspace exceeds --hard-limit "
            "or meets/exceeds --freeze-threshold (even untouched files in --diff mode)."
        ),
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    if args.soft_limit <= 0:
        parser.error("--soft-limit must be > 0")
    if args.hard_limit < args.soft_limit:
        parser.error("--hard-limit must be >= --soft-limit")
    if args.freeze_threshold <= args.hard_limit:
        parser.error("--freeze-threshold must be > --hard-limit")
    if args.max_oversized_growth < 0:
        parser.error("--max-oversized-growth must be >= 0")
    if args.max_oversized_added < 0:
        parser.error("--max-oversized-added must be >= 0")

    try:
        hint_tokens = _extract_raw_scan_tokens(args.scan_dirs)
        repo_root = detect_repo_root(args.repo_root, hint_tokens)
        if not repo_root.is_dir():
            print(f"[FAIL] Repo root does not exist: {repo_root}", file=sys.stderr)
            return 2
        scan_dirs = normalize_scan_dirs(args.scan_dirs, repo_root)
    except ValueError as exc:
        parser.error(str(exc))
    except OSError as exc:
        print(
            f"[FAIL] Cannot access repo root {args.repo_root or '.'}: {exc}",
            file=sys.stderr,
        )
        return 2
    except RuntimeError as exc:
        parser.error(str(exc))

    if args.diff:
        return run_diff_mode(
            repo_root=repo_root,
            scan_dirs=scan_dirs,
            soft_limit=args.soft_limit,
            hard_limit=args.hard_limit,
            freeze_threshold=args.freeze_threshold,
            max_oversized_growth=args.max_oversized_growth,
            max_oversized_added=args.max_oversized_added,
            strict_all=args.strict_all,
        )

    return run_inventory_mode(
        repo_root=repo_root,
        scan_dirs=scan_dirs,
        soft_limit=args.soft_limit,
        hard_limit=args.hard_limit,
        freeze_threshold=args.freeze_threshold,
        top_n=args.top,
        strict_all=args.strict_all,
    )


if __name__ == "__main__":
    raise SystemExit(main())
