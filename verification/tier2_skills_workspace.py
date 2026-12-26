from __future__ import annotations

import ast
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

from models import (
    SuiteCollector,
    fm_str,
    get_swift_script_help,
    has_cli_flag,
    parse_skill_frontmatter,
    probe_swift_size_in_tempdir,
    read_utf8_strict,
)
from tier2_skills_catalog import (
    SKILL_NAME_RE,
    find_broken_skill_md_links,
    run_tier2_skills_catalog_and_suite,
    walk_no_follow,
    walk_no_follow_with_errors,
)

RESERVED_DELIVERABLE_MD = frozenset({
    "PROJECT.md",
    "SKILL.md",
    "DESIGN_PLAN_ZH.md",
    "SKILL_GOVERNANCE_AND_TOKENS_ZH.md",
    "module-boundaries.md",
    "brand-spec.md",
    "TEST_INFRA.md",
    "TEST_READY.md",
})

GIT_REMOTE_SECTION_RE = re.compile(r"^\s*\[\s*remote(?:\s+|\")", re.IGNORECASE | re.MULTILINE)


def _extract_scan_dirs_and_haskell_leaks(tree: ast.AST) -> tuple[list[str], list[str]]:
    """Resolve *SCAN_DIR* string literals across Assign/AnnAssign aliases and check docstrings."""
    docstring_ids: set[int] = set()
    bindings: dict[str, list[ast.AST]] = {}
    for node in ast.walk(tree):
        if isinstance(node, (ast.Module, ast.ClassDef, ast.FunctionDef, ast.AsyncFunctionDef)):
            if (
                node.body
                and isinstance(node.body[0], ast.Expr)
                and isinstance(node.body[0].value, ast.Constant)
                and isinstance(node.body[0].value.value, str)
            ):
                docstring_ids.add(id(node.body[0].value))
        if isinstance(node, ast.Assign) and node.value is not None:
            for tgt in node.targets:
                if isinstance(tgt, ast.Name):
                    bindings.setdefault(tgt.id, []).append(node.value)
        elif isinstance(node, ast.AnnAssign) and node.value is not None:
            if isinstance(node.target, ast.Name):
                bindings.setdefault(node.target.id, []).append(node.value)

    def _resolve_expr_strs(expr: ast.AST, visited: set[str]) -> list[str]:
        found: list[str] = []
        for sub in ast.walk(expr):
            if isinstance(sub, ast.Constant) and isinstance(sub.value, str):
                found.append(sub.value)
            elif isinstance(sub, ast.Name) and sub.id not in visited and sub.id in bindings:
                visited.add(sub.id)
                for ref_val in bindings[sub.id]:
                    found.extend(_resolve_expr_strs(ref_val, visited))
        return found

    scan_literals: list[str] = []
    for sym, vals in bindings.items():
        if "SCAN_DIR" in sym.upper():
            for val_node in vals:
                for lit in _resolve_expr_strs(val_node, {sym}):
                    if lit not in scan_literals:
                        scan_literals.append(lit)

    haskell_hits: list[str] = [s for s in scan_literals if re.search(r"haskell", s, re.I)]
    for node in ast.walk(tree):
        if (
            isinstance(node, ast.Constant)
            and isinstance(node.value, str)
            and id(node) not in docstring_ids
            and "HaskellLearning" in node.value
            and node.value not in haskell_hits
        ):
            haskell_hits.append(node.value)
    return scan_literals, haskell_hits


def run_tier2_skills_workspace(c: SuiteCollector) -> None:
    root = c.root
    skills_dir = root / ".agents" / "skills"
    s1_dir = skills_dir / "swift-software-engineering"
    all_dirs, all_files, walk_errs = walk_no_follow_with_errors(root)

    # --- F1: Strict Workspace Negative Constraints N1-N4, N6, N9 (6 checks) ---
    def _t2_f01_01() -> tuple[bool, str]:
        swifts = [str(p.relative_to(root)) for p in all_files if p.name.lower().endswith(".swift") and p.name != "Package.swift"]
        pkg = [str(p.relative_to(root)) for p in all_files if p.name == "Package.swift"]
        offenders = swifts + pkg
        ok = not offenders and not walk_errs
        msg = "0 .swift files under --root" if ok else f"swifts={offenders[:6]}, walk_errors={walk_errs[:3]}"
        return ok, msg

    c.check("T2-F01-01", 2, "F1", "N1: Zero .swift application source files anywhere under --root", _t2_f01_01)

    def _t2_f01_02() -> tuple[bool, str]:
        bad: list[str] = []
        for p in all_dirs + all_files:
            nm = p.name
            low = nm.lower()
            if nm in ("Package.swift", "Package.resolved", "Podfile", ".build") or low.endswith(
                (".xcodeproj", ".xcworkspace", ".pbxproj", ".podspec")
            ):
                bad.append(str(p.relative_to(root)))
        return (not bad, "0 Xcode/SwiftPM/CocoaPods manifests" if not bad else f"Offenders: {bad[:8]}")

    c.check("T2-F01-02", 2, "F1", "N1: Zero Xcode or SwiftPM project/build files anywhere under --root", _t2_f01_02)

    def _t2_f01_03() -> tuple[bool, str]:
        sk_dirs, sk_files = walk_no_follow(skills_dir)
        nested_git = [
            str(p.relative_to(root))
            for p in sk_dirs + sk_files
            if p.name in (".git", ".gitmodules")
        ]
        remotes: list[str] = []
        git_cfg = root / ".git" / "config"
        cfg_txt, _ = read_utf8_strict(git_cfg)
        if cfg_txt and GIT_REMOTE_SECTION_RE.search(cfg_txt):
            remotes.append(".git/config [remote]")
        try:
            has_git = (root / ".git").exists()
        except OSError:
            has_git = False
        if has_git:
            proc = subprocess.run(
                ["git", "-C", str(root), "remote", "-v"],
                capture_output=True, text=True, timeout=5, check=False,
            )
            if proc.returncode == 0 and proc.stdout.strip():
                remotes.append(proc.stdout.strip().splitlines()[0])
        deploy_names = {"vercel.json", ".vercel", "dockerfile", "fly.toml", "netlify.toml", "firebase.json"}
        deploy_hits = [
            str(p.relative_to(root))
            for p in all_dirs + all_files
            if p.name.lower() in deploy_names
            or str(p.relative_to(root)).startswith(".github/workflows")
        ]
        ok = not nested_git and not remotes and not deploy_hits
        return ok, f"nested_git={nested_git}, remotes={remotes}, deploy_configs={deploy_hits}"

    c.check("T2-F01-03", 2, "F1", "N3/N4: Zero nested .git in .agents/skills, zero git remotes, zero deploy configs", _t2_f01_03)

    def _t2_f01_04() -> tuple[bool, str]:
        hits = [
            str(p.relative_to(root))
            for p in all_files
            if p.name.lower() in ("agents.md", "gemini.md")
        ]
        return (not hits, "0 AGENTS.md / GEMINI.md files" if not hits else f"Found: {hits}")

    c.check("T2-F01-04", 2, "F1", "F1: Zero AGENTS.md or GEMINI.md rule files polluting workspace or skills", _t2_f01_04)

    def _t2_f01_05() -> tuple[bool, str]:
        tw_dir = root / ".agents" / "teamwork"
        try:
            if not tw_dir.exists():
                return True, ".agents/teamwork absent (clean)"
        except OSError as exc:
            return False, f"OS error checking .agents/teamwork: {exc}"
        _, tw_files = walk_no_follow(tw_dir)
        non_md = [str(p.relative_to(root)) for p in tw_files if p.is_symlink() or p.suffix.lower() != ".md"]
        misplaced = [str(p.relative_to(root)) for p in tw_files if p.name in RESERVED_DELIVERABLE_MD]
        ok = not non_md and not misplaced
        return ok, f"teamwork_files={len(tw_files)}, non_md={non_md}, misplaced_deliverables={misplaced}"

    c.check("T2-F01-05", 2, "F1", "N6: .agents/teamwork/** contains ONLY coordination .md metadata", _t2_f01_05)

    def _t2_f01_06() -> tuple[bool, str]:
        escaped: list[str] = []
        for p in all_dirs + all_files:
            try:
                is_link = p.is_symlink()
            except OSError:
                is_link = False
            if is_link:
                try:
                    target = p.resolve(strict=True)
                    if not target.is_relative_to(root):
                        escaped.append(f"{p.relative_to(root)} -> {target}")
                except (OSError, RuntimeError):
                    escaped.append(f"{p.relative_to(root)} (broken/loop symlink)")
        hardcoded_tmp: list[str] = []
        tmp_prefix = "/" + "tmp/"
        v_dir = root / "verification"
        check_py_targets = list(v_dir.glob("*.py")) if v_dir.is_dir() else []
        sk_script = s1_dir / "scripts" / "check_swift_sizes.py"
        if sk_script.is_file():
            check_py_targets.append(sk_script)
        for pf in check_py_targets:
            src, _ = read_utf8_strict(pf)
            if not src:
                continue
            tree = ast.parse(src, filename=str(pf))
            for node in ast.walk(tree):
                if isinstance(node, ast.Constant) and isinstance(node.value, str):
                    if node.value.startswith(tmp_prefix):
                        hardcoded_tmp.append(f"{pf.name}:{node.value}")
        ok = not escaped and not hardcoded_tmp
        return ok, f"escaping_symlinks={escaped}, hardcoded_tmp_paths={hardcoded_tmp}"

    c.check("T2-F01-06", 2, "F1", "N2/N9: Zero symlinks escaping --root and zero hardcoded /tmp paths", _t2_f01_06)

    # --- F2: swift-software-engineering & check_swift_sizes.py Behavioral Probes (6 checks) ---
    script_path = s1_dir / "scripts" / "check_swift_sizes.py"

    def _t2_f02_01() -> tuple[bool, str]:
        src, err = read_utf8_strict(script_path)
        if src is None:
            return False, err or "Missing check_swift_sizes.py"
        tree = ast.parse(src, filename=str(script_path))
        non_stdlib: list[str] = []
        for node in ast.walk(tree):
            if isinstance(node, ast.Import):
                for alias in node.names:
                    top = alias.name.split(".")[0]
                    if top not in sys.stdlib_module_names:
                        non_stdlib.append(top)
            elif isinstance(node, ast.ImportFrom) and node.level == 0 and node.module:
                top = node.module.split(".")[0]
                if top not in sys.stdlib_module_names:
                    non_stdlib.append(top)
        scan_literals, haskell_hits = _extract_scan_dirs_and_haskell_leaks(tree)
        has_as = "AgentStudy" in scan_literals and "AgentStudyWidget" in scan_literals
        ok = not non_stdlib and has_as and not haskell_hits
        return ok, f"non_stdlib={non_stdlib}, scan_dirs={scan_literals}, haskell_leaks={haskell_hits}"

    c.check("T2-F02-01", 2, "F2", "AST check: check_swift_sizes.py is pure stdlib and SCAN_DIRS targets AgentStudy", _t2_f02_01)

    def _t2_f02_02() -> tuple[bool, str]:
        fm = parse_skill_frontmatter(s1_dir / "SKILL.md")
        if not fm.valid:
            return False, fm.error
        name = fm_str(fm, "name")
        desc = fm_str(fm, "description")
        name_ok = (
            name is not None
            and desc is not None
            and len(desc) >= 40
            and bool(SKILL_NAME_RE.match(name))
            and 1 <= len(name) <= 64
            and name == s1_dir.name
        )
        lines_ok = 40 <= fm.total_lines < 500
        no_xcodeproj = "HaskellLearning.xcodeproj" not in fm.body
        broken = find_broken_skill_md_links(s1_dir, fm.body)
        ok = name_ok and lines_ok and no_xcodeproj and not broken
        return ok, f"name={name!r}, lines={fm.total_lines}, no_old_xcodeproj={no_xcodeproj}, broken_links={broken}"

    c.check("T2-F02-02", 2, "F2", "agentskills.io frontmatter & <500L boundary on swift-software-engineering/SKILL.md", _t2_f02_02)

    def _t2_f02_03() -> tuple[bool, str]:
        if not script_path.is_file():
            return False, "Missing check_swift_sizes.py"
        pid = os.getpid()
        with tempfile.TemporaryDirectory(prefix=f"agent_study_sub_tmp_{pid}_") as sub_tmp:
            sub_tmp_path = Path(sub_tmp)
            sub_env = {"TMPDIR": str(sub_tmp_path), "TMP": str(sub_tmp_path), "TEMP": str(sub_tmp_path)}
            p_inv = probe_swift_size_in_tempdir(
                c, script_path, {"AgentStudy/Features/HealthyLessonView.swift": 300},
                extra_env=sub_env, tmp_parent=sub_tmp_path,
            )
            p_dif = probe_swift_size_in_tempdir(
                c, script_path, {"AgentStudy/Features/HealthyLessonView.swift": 300}, ("--diff",),
                extra_env=sub_env, tmp_parent=sub_tmp_path,
            )
            leaked = sorted(p.name for p in sub_tmp_path.iterdir())
        pid_leaked = sorted(
            p.name for p in Path(tempfile.gettempdir()).glob(f"agent_study_swift_probe_{pid}_*")
        )
        all_leaked = leaked + pid_leaked
        out_inv = (p_inv.stdout or "") + (p_inv.stderr or "")
        out_dif = (p_dif.stdout or "") + (p_dif.stderr or "")
        ok = (
            p_inv.returncode == 0
            and p_dif.returncode == 0
            and "[PASS]" in out_dif
            and "[FAIL]" not in (out_inv + out_dif)
            and "[WARN]" not in out_dif
            and not all_leaked
        )
        return ok, f"inv_rc={p_inv.returncode}, diff_rc={p_dif.returncode}, leaked_tmp={all_leaked}"

    c.check("T2-F02-03", 2, "F2", "Behavioral probe #1: 300-line .swift file -> exit 0 [PASS] with zero /tmp leak", _t2_f02_03)

    def _t2_f02_04() -> tuple[bool, str]:
        if not script_path.is_file():
            return False, "Missing check_swift_sizes.py"
        proc = probe_swift_size_in_tempdir(c, script_path, {"AgentStudy/Features/WatchZoneView.swift": 520}, ("--diff",))
        out = (proc.stdout or "") + (proc.stderr or "")
        ok = proc.returncode == 0 and "[WARN]" in out and "[FAIL]" not in out
        return ok, f"rc={proc.returncode}, has_WARN={'[WARN]' in out}, out={out.strip()[:120]!r}"

    c.check("T2-F02-04", 2, "F2", "Behavioral probe #2: 520-line .swift file -> emits [WARN] and exits 0", _t2_f02_04)

    def _t2_f02_05() -> tuple[bool, str]:
        if not script_path.is_file():
            return False, "Missing check_swift_sizes.py"
        rel_f = "AgentStudy/Features/OversizedView.swift"
        p_ng = probe_swift_size_in_tempdir(
            c, script_path, {rel_f: 700}, ("--diff",), init_git=False
        )
        p_git_u = probe_swift_size_in_tempdir(
            c, script_path, {rel_f: 700}, ("--diff",), init_git=True
        )
        p_git_m = probe_swift_size_in_tempdir(
            c, script_path, {rel_f: 700}, ("--diff",), init_git=True, committed_files={rel_f: 120}
        )
        out_ng = (p_ng.stdout or "") + (p_ng.stderr or "")
        out_gu = (p_git_u.stdout or "") + (p_git_u.stderr or "")
        out_gm = (p_git_m.stdout or "") + (p_git_m.stderr or "")
        ok = (
            p_ng.returncode != 0 and "[FAIL]" in out_ng
            and p_git_u.returncode != 0 and "[FAIL]" in out_gu
            and p_git_m.returncode != 0 and "[FAIL]" in out_gm
        )
        return (
            ok,
            f"nongit_rc={p_ng.returncode}, git_untracked_rc={p_git_u.returncode}, git_modified_rc={p_git_m.returncode}",
        )

    c.check("T2-F02-05", 2, "F2", "Behavioral probe #3: 700-line oversized .swift file -> non-zero exit & [FAIL] (non-git & git)", _t2_f02_05)

    def _t2_f02_06() -> tuple[bool, str]:
        if not script_path.is_file():
            return False, "Missing check_swift_sizes.py"
        p_dif = probe_swift_size_in_tempdir(c, script_path, {"AgentStudy/Features/MonolithView.swift": 850}, ("--diff",))
        out_dif = (p_dif.stdout or "") + (p_dif.stderr or "")
        dif_ok = p_dif.returncode != 0 and "[FAIL]" in out_dif
        help_txt = get_swift_script_help(c, script_path)
        strict_ok = True
        strict_note = "n/a"
        if has_cli_flag(help_txt, "--strict-all"):
            p_st = probe_swift_size_in_tempdir(c, script_path, {"AgentStudy/Features/MonolithView.swift": 850}, ("--strict-all",))
            out_st = (p_st.stdout or "") + (p_st.stderr or "")
            strict_ok = p_st.returncode != 0 and "[FAIL]" in out_st
            strict_note = f"rc={p_st.returncode}"
        return (dif_ok and strict_ok, f"diff_rc={p_dif.returncode}, strict_all={strict_note}")

    c.check("T2-F02-06", 2, "F2", "Behavioral probe #4: 850-line monolith .swift -> non-zero [FAIL] in --diff & --strict-all", _t2_f02_06)

    run_tier2_skills_catalog_and_suite(c)
