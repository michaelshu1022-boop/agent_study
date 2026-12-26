from __future__ import annotations

import ast
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import sys

from analyzers_docs import strip_fenced_code, strip_inline_code
from models import SuiteCollector, fm_str, parse_skill_frontmatter, read_utf8_strict
from tier1_skills_workspace import DESIGN_SIGN_SKILL_REFS, SWIFTUI_PRO_REFS

SKILL_NAME_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
SKILL_MD_LINK_RE = re.compile(
    r"(?:!\[[^\]]*\]|(?<!!)\[[^\]]+\])\((?!https?:|#|mailto:|data:)([^)]+)\)",
    re.IGNORECASE,
)


def find_broken_skill_md_links(skill_dir: Path, md_body: str) -> list[str]:
    clean_md = strip_inline_code(strip_fenced_code(md_body)[0])
    try:
        sd_res = skill_dir.resolve(strict=True)
    except (OSError, RuntimeError):
        return [f"<unresolvable {skill_dir.name}>"]
    broken: list[str] = []
    for raw_lk in SKILL_MD_LINK_RE.findall(clean_md):
        rel = raw_lk.split("#", 1)[0].split("?", 1)[0].strip()
        if not rel:
            continue
        if " " in rel and (rel.endswith('"') or rel.endswith("'")):
            rel = rel.split(None, 1)[0].strip()
        if rel.startswith("/") or Path(rel).is_absolute():
            broken.append(f"{rel} (absolute)")
            continue
        try:
            target = (skill_dir / rel).resolve(strict=True)
            if not target.is_relative_to(sd_res):
                broken.append(f"{rel} (escapes {skill_dir.name})")
        except (OSError, RuntimeError):
            broken.append(rel)
    return broken


def walk_no_follow_with_errors(base: Path) -> tuple[list[Path], list[Path], list[str]]:
    dirs: list[Path] = []
    files: list[Path] = []
    errors: list[str] = []
    try:
        if not base.exists():
            return dirs, files, errors
    except OSError as exc:
        return dirs, files, [str(exc)]

    def _on_err(err: OSError) -> None:
        errors.append(str(err))

    for dirpath, dirnames, filenames in os.walk(base, followlinks=False, onerror=_on_err):
        dp = Path(dirpath)
        for dn in dirnames:
            p = dp / dn
            try:
                is_link = p.is_symlink()
            except OSError as exc:
                errors.append(str(exc))
                continue
            if is_link:
                files.append(p)
            else:
                dirs.append(p)
        for fn in filenames:
            files.append(dp / fn)
    return dirs, files, errors


def walk_no_follow(base: Path) -> tuple[list[Path], list[Path]]:
    dirs, files, _ = walk_no_follow_with_errors(base)
    return dirs, files


def run_tier2_skills_catalog_and_suite(c: SuiteCollector) -> None:
    root = c.root
    skills_dir = root / ".agents" / "skills"
    s2_dir = skills_dir / "swiftui-design-skill"
    s3_dir = skills_dir / "swiftui-pro"

    # --- F3: swiftui-design-skill Boundary & Integrity Checks (5 checks) ---
    def _t2_f03_01() -> tuple[bool, str]:
        fm = parse_skill_frontmatter(s2_dir / "SKILL.md")
        if not fm.valid:
            return False, fm.error
        name = fm_str(fm, "name")
        desc = fm_str(fm, "description")
        lic = fm_str(fm, "license")
        ok = (
            name is not None
            and desc is not None
            and lic is not None
            and bool(SKILL_NAME_RE.match(name))
            and name == s2_dir.name == "swiftui-design-skill"
            and 40 <= len(desc) <= 1024
            and "MIT" in lic.upper()
        )
        return ok, f"name={name!r}, desc_len={len(desc) if desc is not None else 'non-str'}, license={lic!r}"

    c.check("T2-F03-01", 2, "F3", "agentskills.io frontmatter regex & directory-match on swiftui-design-skill", _t2_f03_01)

    def _t2_f03_02() -> tuple[bool, str]:
        fm = parse_skill_frontmatter(s2_dir / "SKILL.md")
        ok = fm.valid and 60 <= fm.total_lines < 500
        return ok, f"total_lines={fm.total_lines} (expected 60..499)"

    c.check("T2-F03-02", 2, "F3", "swiftui-design-skill/SKILL.md progressive-disclosure line budget (< 500L)", _t2_f03_02)

    def _t2_f03_03() -> tuple[bool, str]:
        fm = parse_skill_frontmatter(s2_dir / "SKILL.md")
        txt, err = read_utf8_strict(s2_dir / "SKILL.md")
        if txt is None:
            return False, err or "Missing SKILL.md"
        refs = sorted(set(re.findall(r"(?:references|templates)/[a-z0-9-]+\.md", txt)))
        s2_res = s2_dir.resolve()
        missing: list[str] = []
        for r in refs:
            try:
                rp = (s2_dir / r).resolve(strict=True)
                if not rp.is_file() or not rp.is_relative_to(s2_res) or rp.stat().st_size == 0:
                    missing.append(r)
            except (OSError, RuntimeError):
                missing.append(r)
        broken_md = find_broken_skill_md_links(s2_dir, fm.body if fm.valid else txt)
        exp_all = all(f"references/{fn}" in refs for fn in DESIGN_SIGN_SKILL_REFS) and "templates/brand-spec.md" in refs
        return (len(refs) >= 6 and exp_all and not missing and not broken_md, f"referenced={refs}, missing={missing}, broken_links={broken_md}")

    c.check("T2-F03-03", 2, "F3", "100% internal reference & template link resolution in swiftui-design-skill/SKILL.md", _t2_f03_03)

    def _t2_f03_04() -> tuple[bool, str]:
        txt, err = read_utf8_strict(s2_dir / "metadata.json")
        if txt is None:
            return False, err or "Missing metadata.json"
        data = json.loads(txt)
        ver = str(data.get("version", ""))
        ver_ok = bool(re.match(r"^\d+\.\d+\.\d+$", ver))
        refs = data.get("references")
        refs_ok = isinstance(refs, list) and len(refs) >= 1 and all(
            isinstance(u, str) and u.startswith("https://") for u in refs
        )
        return (ver_ok and refs_ok, f"version={ver!r}, references_count={len(refs) if isinstance(refs, list) else 0}")

    c.check("T2-F03-04", 2, "F3", "swiftui-design-skill/metadata.json strict semver & https references schema", _t2_f03_04)

    def _t2_f03_05() -> tuple[bool, str]:
        d_list, f_list = walk_no_follow(s2_dir)
        junk = [
            str(p.relative_to(s2_dir))
            for p in d_list + f_list
            if p.name in (".git", ".DS_Store", "__pycache__", "node_modules", "AGENTS.md", "GEMINI.md")
            or p.name.lower().endswith(".swift")
        ]
        return (not junk, "0 junk/forbidden files" if not junk else f"Junk found: {junk}")

    c.check("T2-F03-05", 2, "F3", "Clean swiftui-design-skill bundle hygiene (zero .git, .swift, OS junk)", _t2_f03_05)

    # --- F4: swiftui-pro Boundary & Integrity Checks (5 checks) ---
    def _t2_f04_01() -> tuple[bool, str]:
        fm = parse_skill_frontmatter(s3_dir / "SKILL.md")
        if not fm.valid:
            return False, fm.error
        name = fm_str(fm, "name")
        desc = fm_str(fm, "description")
        lic = fm_str(fm, "license")
        no_plugin = not (s3_dir / ".claude-plugin").exists()
        no_double = not (s3_dir / "swiftui-pro").exists()
        ok = (
            name is not None
            and desc is not None
            and lic is not None
            and 40 <= len(desc) <= 1024
            and bool(SKILL_NAME_RE.match(name))
            and name == s3_dir.name == "swiftui-pro"
            and "MIT" in lic.upper()
            and no_plugin
            and no_double
        )
        return ok, f"name={name!r}, license={lic!r}, no_claude_plugin={no_plugin}, no_double_nest={no_double}"

    c.check("T2-F04-01", 2, "F4", "agentskills.io frontmatter & flat extraction boundary on swiftui-pro", _t2_f04_01)

    def _t2_f04_02() -> tuple[bool, str]:
        fm = parse_skill_frontmatter(s3_dir / "SKILL.md")
        ok = fm.valid and 45 <= fm.total_lines < 500
        return ok, f"total_lines={fm.total_lines} (expected 45..499)"

    c.check("T2-F04-02", 2, "F4", "swiftui-pro/SKILL.md progressive-disclosure line budget (< 500L)", _t2_f04_02)

    def _t2_f04_03() -> tuple[bool, str]:
        fm = parse_skill_frontmatter(s3_dir / "SKILL.md")
        txt, err = read_utf8_strict(s3_dir / "SKILL.md")
        if txt is None:
            return False, err or "Missing SKILL.md"
        linked = sorted(set(re.findall(r"references/[a-z0-9-]+\.md", txt)))
        expected = sorted(f"references/{fn}" for fn in SWIFTUI_PRO_REFS)
        s3_res = s3_dir.resolve()
        missing_disk: list[str] = []
        for r in linked:
            try:
                rp = (s3_dir / r).resolve(strict=True)
                if not rp.is_file() or not rp.is_relative_to(s3_res):
                    missing_disk.append(r)
            except (OSError, RuntimeError):
                missing_disk.append(r)
        broken_md = find_broken_skill_md_links(s3_dir, fm.body if fm.valid else txt)
        return (linked == expected and not missing_disk and not broken_md, f"linked={len(linked)}/12, missing_disk={missing_disk}, broken_links={broken_md}")

    c.check("T2-F04-03", 2, "F4", "100% link resolution between swiftui-pro/SKILL.md and all 12 references/*.md", _t2_f04_03)

    def _t2_f04_04() -> tuple[bool, str]:
        yml, err = read_utf8_strict(s3_dir / "agents" / "openai.yaml")
        if yml is None:
            return False, err or "Missing agents/openai.yaml"
        m_sm = re.search(r"icon_small\s*:\s*(?:\"([^\"]+)\"|'([^']+)'|([^\s#]+))", yml)
        m_lg = re.search(r"icon_large\s*:\s*(?:\"([^\"]+)\"|'([^']+)'|([^\s#]+))", yml)
        if not m_sm or not m_lg:
            return False, "Missing icon_small or icon_large in openai.yaml"
        raw_sm = (m_sm.group(1) or m_sm.group(2) or m_sm.group(3) or "").strip()
        raw_lg = (m_lg.group(1) or m_lg.group(2) or m_lg.group(3) or "").strip()
        if not raw_sm or not raw_lg or raw_sm.startswith("/") or raw_lg.startswith("/") or Path(raw_sm).is_absolute() or Path(raw_lg).is_absolute():
            return False, f"Absolute or empty icon path disallowed: small={raw_sm!r}, large={raw_lg!r}"
        try:
            s3_res = s3_dir.resolve(strict=True)
            p_sm = (s3_dir / raw_sm).resolve(strict=True)
            p_lg = (s3_dir / raw_lg).resolve(strict=True)
        except (OSError, RuntimeError) as exc:
            return False, f"Unresolvable openai.yaml icon path: {exc}"
        if not (p_sm.is_file() and p_sm.is_relative_to(s3_res) and p_lg.is_file() and p_lg.is_relative_to(s3_res)):
            return False, f"Icon escape or non-file: small={raw_sm!r}, large={raw_lg!r}"
        png_bytes = (s3_dir / "assets" / "swiftui-pro-icon.png").read_bytes()
        if len(png_bytes) < 24 or not png_bytes.startswith(b"\x89PNG\r\n\x1a\n") or png_bytes[12:16] != b"IHDR":
            return False, "Invalid PNG IHDR header"
        width, height = struct.unpack(">II", png_bytes[16:24])
        return (width > 0 and height > 0, f"icons_resolved=True, png_dimensions={width}x{height}")

    c.check("T2-F04-04", 2, "F4", "agents/openai.yaml asset paths & PNG IHDR binary dimensions valid", _t2_f04_04)

    def _t2_f04_05() -> tuple[bool, str]:
        d_list, f_list = walk_no_follow(s3_dir)
        junk = [
            str(p.relative_to(s3_dir))
            for p in d_list + f_list
            if p.name in (".git", ".DS_Store", "__pycache__", "node_modules", "AGENTS.md", "GEMINI.md", ".claude-plugin")
            or p.name.lower().endswith(".swift")
        ]
        return (not junk, "0 junk/forbidden files" if not junk else f"Junk found: {junk}")

    c.check("T2-F04-05", 2, "F4", "Clean swiftui-pro bundle hygiene (zero .git, .swift, .claude-plugin, OS junk)", _t2_f04_05)

    # --- F21: Suite Integrity, CLI Boundary & Anti-Reward-Hacking Checks (5 checks) ---
    def _t2_f21_01() -> tuple[bool, str]:
        vdir = root / "verification"
        py_files = sorted(vdir.glob("*.py")) if vdir.is_dir() else []
        if not py_files:
            return False, "No verification/*.py modules found"
        sibling_stems = {p.stem for p in py_files}
        bad_imports: list[str] = []
        for pf in py_files:
            src, _ = read_utf8_strict(pf)
            if not src:
                return False, f"Unreadable {pf.name}"
            tree = ast.parse(src, filename=str(pf))
            for node in ast.walk(tree):
                if isinstance(node, ast.Import):
                    for alias in node.names:
                        top = alias.name.split(".")[0]
                        if top not in sys.stdlib_module_names and top not in sibling_stems:
                            bad_imports.append(f"{pf.name}:{top}")
                elif isinstance(node, ast.ImportFrom) and node.level == 0 and node.module:
                    top = node.module.split(".")[0]
                    if top not in sys.stdlib_module_names and top not in sibling_stems:
                        bad_imports.append(f"{pf.name}:{top}")
        return (not bad_imports, f"Checked {len(py_files)} modules; bad_imports={bad_imports}")

    c.check("T2-F21-01", 2, "F21", "AST pure-stdlib enforcement across all verification/*.py modules", _t2_f21_01)

    def _t2_f21_02() -> tuple[bool, str]:
        ids = [r.id for r in c.results]
        id_re = re.compile(r"^T[1-4]-(?:F\d{2}-\d{2}|\d{2})$")
        empty_meta = [r.id for r in c.results if not r.title.strip() or not r.detail.strip()]
        vdir = root / "verification"
        vacuous: list[str] = []
        static_ids: list[str] = []
        tier_files = sorted(vdir.glob("tier*.py")) if vdir.is_dir() else []
        for pf in tier_files:
            src, _ = read_utf8_strict(pf)
            if not src:
                continue
            tree = ast.parse(src, filename=str(pf))
            for node in ast.walk(tree):
                if (
                    isinstance(node, ast.Call)
                    and isinstance(node.func, ast.Attribute)
                    and node.func.attr == "check"
                    and node.args
                    and isinstance(node.args[0], ast.Constant)
                    and isinstance(node.args[0].value, str)
                ):
                    static_ids.append(node.args[0].value)
                if isinstance(node, ast.FunctionDef) and len(node.body) == 1:
                    stmt = node.body[0]
                    if isinstance(stmt, ast.Pass):
                        vacuous.append(f"{pf.name}:{node.name}")
                    elif isinstance(stmt, ast.Return) and isinstance(stmt.value, ast.Tuple) and stmt.value.elts:
                        first = stmt.value.elts[0]
                        if isinstance(first, ast.Constant) and first.value is True:
                            vacuous.append(f"{pf.name}:{node.name}")
        dups = sorted({i for i in ids if ids.count(i) > 1} | {i for i in static_ids if static_ids.count(i) > 1})
        bad_ids = sorted({i for i in (ids + static_ids) if not id_re.match(i)})
        ok = bool(static_ids) and not dups and not bad_ids and not empty_meta and not vacuous
        return ok, f"runtime={len(ids)}, static={len(static_ids)}, dups={dups}, bad_ids={bad_ids}, vacuous={vacuous}"

    c.check("T2-F21-02", 2, "F21", "Unique check IDs, non-empty diagnostics, and zero vacuous check stubs", _t2_f21_02)

    def _t2_f21_03() -> tuple[bool, str]:
        if os.environ.get("AGENT_STUDY_E2E_SUBPROBE") == "1":
            return True, "Skipped nested subprobe (AGENT_STUDY_E2E_SUBPROBE=1 active)"
        runner = root / "verification" / "run_e2e_suite.py"
        if not runner.is_file():
            return False, f"Missing {runner}"
        env = {**os.environ, "AGENT_STUDY_E2E_SUBPROBE": "1", "PYTHONDONTWRITEBYTECODE": "1"}
        p_bad = subprocess.run(
            [sys.executable, "-B", str(runner), "--tier", "99"],
            capture_output=True, text=True, env=env, timeout=10, check=False,
        )
        p_t1 = subprocess.run(
            [sys.executable, "-B", str(runner), "--root", str(root), "--tier", "1", "--json"],
            capture_output=True, text=True, env=env, timeout=30, check=False,
        )
        if p_bad.returncode == 0:
            return False, "--tier 99 unexpectedly exited 0"
        data = json.loads(p_t1.stdout)
        tot = int(data.get("summary", {}).get("total", 0))
        res_list = data.get("results", [])
        req_keys = {"id", "tier", "feature", "title", "passed", "detail"}
        schema_ok = (
            isinstance(res_list, list)
            and tot >= 105
            and len(res_list) == tot
            and all(isinstance(item, dict) and req_keys.issubset(item.keys()) for item in res_list)
        )
        return schema_ok, f"invalid_tier_rc={p_bad.returncode}, tier1_json_total={tot}, schema_ok={schema_ok}"

    c.check("T2-F21-03", 2, "F21", "CLI boundary probe: invalid --tier rejected & --tier 1 --json emits valid schema", _t2_f21_03)

    def _t2_f21_04() -> tuple[bool, str]:
        targets = [root / "TEST_INFRA.md", root / "PROJECT.md"]
        tr = root / "TEST_READY.md"
        if tr.is_file():
            targets.append(tr)
        bad_tokens: list[str] = []
        for tp in targets:
            txt, err = read_utf8_strict(tp)
            if txt is None:
                return False, err or f"Missing {tp.name}"
            prose = strip_inline_code(txt)
            if re.search(r"\b(?:TODO|TBD|FIXME)\b|Lorem\s+ipsum|<commit_sha>", prose, re.I):
                bad_tokens.append(tp.name)
        proj_txt, _ = read_utf8_strict(root / "PROJECT.md")
        commits_ok = bool(proj_txt) and all(
            sha in (proj_txt or "")
            for sha in ("b7ca60ee", "2c82638e", "f2920b63")
        )
        return (not bad_tokens and commits_ok, f"placeholder_hits={bad_tokens}, pinned_commits_in_PROJECT={commits_ok}")

    c.check("T2-F21-04", 2, "F21", "N8 provenance integrity & zero placeholder tokens in TEST_INFRA.md / TEST_READY.md", _t2_f21_04)

    def _t2_f21_05() -> tuple[bool, str]:
        vdir = root / "verification"
        targets = sorted(vdir.glob("tier*.py")) if vdir.is_dir() else []
        runner = vdir / "run_e2e_suite.py"
        if runner.is_file():
            targets.append(runner)
        violations: list[str] = []
        write_attrs = {"write_text", "write_bytes", "rmtree", "unlink", "remove", "mkdir"}
        for pf in targets:
            src, _ = read_utf8_strict(pf)
            if not src:
                continue
            tree = ast.parse(src, filename=str(pf))
            for node in ast.walk(tree):
                if isinstance(node, ast.Call):
                    if isinstance(node.func, ast.Attribute) and node.func.attr in write_attrs:
                        violations.append(f"{pf.name}:L{node.lineno}:{node.func.attr}")
                    elif isinstance(node.func, ast.Name) and node.func.id == "open" and len(node.args) >= 2:
                        m_arg = node.args[1]
                        if isinstance(m_arg, ast.Constant) and isinstance(m_arg.value, str) and any(
                            ch in m_arg.value for ch in ("w", "a", "+")
                        ):
                            violations.append(f"{pf.name}:L{node.lineno}:open({m_arg.value!r})")
        return (not violations, f"Inspected {len(targets)} runner/tier modules; write_violations={violations}")

    c.check("T2-F21-05", 2, "F21", "Read-only runner guarantee — zero direct filesystem writes in tier*.py & run_e2e_suite.py", _t2_f21_05)
