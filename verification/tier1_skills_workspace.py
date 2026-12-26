from __future__ import annotations

import ast
import json
import re
import xml.etree.ElementTree as ET

from models import (
    SuiteCollector,
    fm_str,
    invoke_check_swift_sizes,
    parse_skill_frontmatter,
    read_utf8_strict,
)

DESIGN_SIGN_SKILL_REFS = (
    "anti-ai-slop.md",
    "design-review.md",
    "layout-patterns.md",
    "swift-extensions.md",
    "typography-color.md",
)

SWIFTUI_PRO_REFS = (
    "accessibility.md",
    "api.md",
    "data.md",
    "design.md",
    "hygiene.md",
    "localization.md",
    "navigation.md",
    "performance.md",
    "performance-plus.md",
    "resizability.md",
    "swift.md",
    "views.md",
)

REQUIRED_DESIGN_FILES = (
    "index.html",
    "styles/tokens.css",
    "direction-a-craft-notebook.html",
    "direction-b-duolingo-quest.html",
    "direction-c-bento-harness-lab.html",
    "direction-d-flash-clinic.html",
    "direction-e-widgets-island-lottie.html",
    "assets/direction-a-board.svg",
    "assets/direction-b-board.svg",
    "assets/direction-c-board.svg",
    "assets/direction-d-board.svg",
    "assets/direction-e-board.svg",
)


def run_tier1_skills_workspace(c: SuiteCollector) -> None:
    root = c.root
    skills_dir = root / ".agents" / "skills"
    s1_dir = skills_dir / "swift-software-engineering"
    s2_dir = skills_dir / "swiftui-design-skill"
    s3_dir = skills_dir / "swiftui-pro"

    # --- F1: Workspace Structure & Deliverable Boundary Foundation (6 checks) ---
    c.check(
        "T1-F01-01", 1, "F1",
        "Workspace root exists and directory name includes agent_study",
        lambda: (
            root.is_dir() and "agent_study" in root.name.lower(),
            f"root={root} (exists={root.is_dir()})",
        ),
    )

    def _f01_02() -> tuple[bool, str]:
        req = [skills_dir, root / "docs", root / "design", root / "verification"]
        missing = [str(p.relative_to(root)) for p in req if not p.is_dir()]
        return (not missing, "All 4 top-level dirs present" if not missing else f"Missing: {missing}")

    c.check("T1-F01-02", 1, "F1", "Required top-level directories exist", _f01_02)

    def _f01_03() -> tuple[bool, str]:
        txt, err = read_utf8_strict(root / "PROJECT.md")
        if txt is None:
            return False, err or "Missing PROJECT.md"
        needed = ("agent_study", "swift-software-engineering", "swiftui-design-skill", "swiftui-pro")
        miss = [k for k in needed if k not in txt]
        ok = len(txt.encode("utf-8")) >= 1000 and not miss
        return ok, f"PROJECT.md size={len(txt.encode('utf-8'))}B, missing_keys={miss}"

    c.check("T1-F01-03", 1, "F1", "PROJECT.md exists and declares Round 1 architecture", _f01_03)

    def _f01_04() -> tuple[bool, str]:
        missing = [d.name for d in (s1_dir, s2_dir, s3_dir) if not d.is_dir()]
        return (not missing, "All 3 skill dirs present" if not missing else f"Missing skills: {missing}")

    c.check("T1-F01-04", 1, "F1", "Three project-local skill directories exist under .agents/skills/", _f01_04)

    def _f01_05() -> tuple[bool, str]:
        design_ok = (root / "design").is_dir() and (root / "design" / "index.html").is_file()
        app_dirs = [d for d in ("AgentStudy", "AgentStudyWidget", "Sources", "App") if (root / d).exists()]
        return (
            design_ok and not app_dirs,
            f"design/index.html={design_ok}, unexpected_app_source_dirs={app_dirs}",
        )

    c.check("T1-F01-05", 1, "F1", "Reference UI mockups directory sits outside application source", _f01_05)

    def _f01_06() -> tuple[bool, str]:
        dp = (root / "docs" / "DESIGN_PLAN_ZH.md").is_file()
        sg = (root / "docs" / "SKILL_GOVERNANCE_AND_TOKENS_ZH.md").is_file()
        return (dp and sg, f"DESIGN_PLAN_ZH.md={dp}, SKILL_GOVERNANCE_AND_TOKENS_ZH.md={sg}")

    c.check("T1-F01-06", 1, "F1", "Master Chinese design documentation directory is populated", _f01_06)

    # --- F2: Skill #1 Adapted swift-software-engineering (6 checks) ---
    def _f02_01() -> tuple[bool, str]:
        fm = parse_skill_frontmatter(s1_dir / "SKILL.md")
        if not fm.valid:
            return False, fm.error
        name = fm_str(fm, "name")
        desc = fm_str(fm, "description")
        name_ok = name == "swift-software-engineering"
        adapted = bool(re.search(r"agent_study|AgentStudy", fm.body))
        return (
            name_ok and desc is not None and len(desc) >= 40 and adapted,
            f"name={fm.fields.get('name')!r}, desc_len={len(desc) if desc is not None else 'non-str'}, mentions_AgentStudy={adapted}",
        )

    c.check("T1-F02-01", 1, "F2", "swift-software-engineering/SKILL.md has valid frontmatter for agent_study", _f02_01)

    def _f02_02() -> tuple[bool, str]:
        txt, err = read_utf8_strict(s1_dir / "references" / "module-boundaries.md")
        if txt is None:
            return False, err or "Missing module-boundaries.md"
        has_targets = "AgentStudy" in txt and "AgentStudyWidget" in txt
        layers = [
            k for k in ("App", "Features", "DesignSystem", "Theme", "InteractiveLabs", "Services", "Models")
            if re.search(rf"\b{k}\b", txt)
        ]
        ok = len(txt.encode("utf-8")) >= 600 and has_targets and len(layers) >= 5
        return ok, f"bytes={len(txt.encode('utf-8'))}, has_targets={has_targets}, layers={layers}"

    c.check("T1-F02-02", 1, "F2", "references/module-boundaries.md defines AgentStudy & AgentStudyWidget 1-way DAG", _f02_02)

    def _f02_03() -> tuple[bool, str]:
        t1, _ = read_utf8_strict(s1_dir / "SKILL.md")
        t2, _ = read_utf8_strict(s1_dir / "references" / "module-boundaries.md")
        comb = (t1 or "") + "\n" + (t2 or "")
        soft = bool(re.search(r"\b(?:400|500)\b", comb))
        hard = bool(re.search(r"\b(?:550|650)\b", comb))
        freeze = bool(re.search(r"\b(?:600|800)\b", comb))
        body_cap = bool(re.search(r"\b80\b", comb) and re.search(r"\bbody\b", comb))
        json_sep = bool(re.search(r"\bjson\b|Curriculum|Resources", comb, re.I))
        ok = soft and hard and freeze and body_cap and json_sep
        return ok, f"soft={soft}, hard={hard}, freeze={freeze}, body<=80={body_cap}, json_sep={json_sep}"

    c.check("T1-F02-03", 1, "F2", "File-size caps, body <= 80L, and JSON curriculum separation documented", _f02_03)

    def _f02_04() -> tuple[bool, str]:
        t1, _ = read_utf8_strict(s1_dir / "SKILL.md")
        t2, _ = read_utf8_strict(s1_dir / "references" / "module-boundaries.md")
        comb = (t1 or "") + "\n" + (t2 or "")
        hits = {
            "init": bool(re.search(r"\binit\b", comb)),
            "ViewBuilder": "@ViewBuilder" in comb,
            "Observable_or_State": bool(re.search(r"@Observable|@State\b", comb)),
            "Sendable": "Sendable" in comb,
        }
        return (all(hits.values()), f"checklist_items={hits}")

    c.check("T1-F02-04", 1, "F2", "Cross-file Swift compiler & Swift 6 Sendable checklist preserved", _f02_04)

    def _f02_05() -> tuple[bool, str]:
        script = s1_dir / "scripts" / "check_swift_sizes.py"
        if not script.is_file():
            return False, f"Missing {script}"
        proc = invoke_check_swift_sizes(c, script, root)
        out = (proc.stdout or "") + (proc.stderr or "")
        ok = proc.returncode == 0 and "[FAIL]" not in out
        return ok, f"exit={proc.returncode}, output={out.strip()[:140]!r}"

    c.check("T1-F02-05", 1, "F2", "scripts/check_swift_sizes.py runs cleanly in inventory mode on --root", _f02_05)

    def _f02_06() -> tuple[bool, str]:
        script = s1_dir / "scripts" / "check_swift_sizes.py"
        if not script.is_file():
            return False, f"Missing {script}"
        proc = invoke_check_swift_sizes(c, script, root, extra_args=("--diff",))
        out = (proc.stdout or "") + (proc.stderr or "")
        ok = proc.returncode == 0 and "[PASS]" in out and "[FAIL]" not in out
        return ok, f"exit={proc.returncode}, output={out.strip()[:140]!r}"

    c.check("T1-F02-06", 1, "F2", "scripts/check_swift_sizes.py --diff exits 0 [PASS] on design-only --root", _f02_06)

    # --- F3: Skill #2 swiftui-design-skill Installation (5 checks) ---
    def _f03_01() -> tuple[bool, str]:
        fm = parse_skill_frontmatter(s2_dir / "SKILL.md")
        if not fm.valid:
            return False, fm.error
        name = fm_str(fm, "name")
        desc = fm_str(fm, "description")
        ok = name == "swiftui-design-skill" and desc is not None and len(desc) >= 40
        return ok, f"name={fm.fields.get('name')!r}, desc_len={len(desc) if desc is not None else 'non-str'}"

    c.check("T1-F03-01", 1, "F3", "swiftui-design-skill/SKILL.md exists with valid frontmatter", _f03_01)

    def _f03_02() -> tuple[bool, str]:
        lic, lerr = read_utf8_strict(s2_dir / "LICENSE")
        meta_txt, merr = read_utf8_strict(s2_dir / "metadata.json")
        if lic is None or meta_txt is None:
            return False, lerr or merr or "Missing LICENSE or metadata.json"
        data = json.loads(meta_txt)
        lic_ok = len(lic.encode("utf-8")) >= 500 and "MIT" in lic
        meta_ok = (
            isinstance(data, dict)
            and bool(str(data.get("version", "")).strip())
            and "wholiver" in str(data.get("author", "")).lower()
            and bool(data.get("abstract") or data.get("description") or data.get("references"))
        )
        return (lic_ok and meta_ok, f"license_MIT={lic_ok}, metadata_keys={sorted(data.keys())}")

    c.check("T1-F03-02", 1, "F3", "LICENSE and valid metadata.json exist with expected schema", _f03_02)

    def _f03_03() -> tuple[bool, str]:
        bad: list[str] = []
        for fn in DESIGN_SIGN_SKILL_REFS:
            txt, err = read_utf8_strict(s2_dir / "references" / fn)
            if txt is None or len(txt.encode("utf-8")) < 400:
                bad.append(f"{fn} ({err or 'too small'})")
        return (not bad, "All 5 references/*.md verified (>=400B)" if not bad else f"Issues: {bad}")

    c.check("T1-F03-03", 1, "F3", "All 5 required swiftui-design-skill references/*.md exist and are substantive", _f03_03)

    def _f03_04() -> tuple[bool, str]:
        txt, err = read_utf8_strict(s2_dir / "templates" / "brand-spec.md")
        if txt is None:
            return False, err or "Missing brand-spec.md"
        ok = (
            len(txt.encode("utf-8")) >= 300
            and bool(re.search(r"Light", txt, re.I))
            and bool(re.search(r"Dark", txt, re.I))
            and bool(re.search(r"Typography|Font", txt, re.I))
            and bool(re.search(r"Spacing|Radius|Corner", txt, re.I))
        )
        return ok, f"brand-spec.md size={len(txt.encode('utf-8'))}B"

    c.check("T1-F03-04", 1, "F3", "templates/brand-spec.md exists with token specification sections", _f03_04)

    def _f03_05() -> tuple[bool, str]:
        parts = []
        for rel in ("SKILL.md", "references/anti-ai-slop.md", "references/design-review.md"):
            t, _ = read_utf8_strict(s2_dir / rel)
            if t:
                parts.append(t)
        comb = "\n".join(parts)
        anti = bool(re.search(r"gradient|purple|slop|emoji|Inter", comb, re.I))
        schools = sum(
            1 for s in ("Warm Minimal", "Editorial", "Expressive", "Functional", "Informational")
            if re.search(s, comb, re.I)
        )
        rubric = bool(re.search(r"7\s*/\s*10|>= ?7|five|5", comb, re.I))
        return (anti and schools >= 3 and rubric, f"anti_slop={anti}, schools={schools}, rubric={rubric}")

    c.check("T1-F03-05", 1, "F3", "Anti-AI-Slop rules, design schools, and 5-dimension review concepts present", _f03_05)

    # --- F4: Skill #3 swiftui-pro Installation (5 checks) ---
    def _f04_01() -> tuple[bool, str]:
        fm = parse_skill_frontmatter(s3_dir / "SKILL.md")
        if not fm.valid:
            return False, fm.error
        name = fm_str(fm, "name")
        desc = fm_str(fm, "description")
        ok = name == "swiftui-pro" and desc is not None and len(desc) >= 40
        return ok, f"name={fm.fields.get('name')!r}, desc_len={len(desc) if desc is not None else 'non-str'}"

    c.check("T1-F04-01", 1, "F4", "swiftui-pro/SKILL.md exists with valid frontmatter", _f04_01)

    def _f04_02() -> tuple[bool, str]:
        lic, lerr = read_utf8_strict(s3_dir / "LICENSE")
        yml, yerr = read_utf8_strict(s3_dir / "agents" / "openai.yaml")
        if lic is None or yml is None:
            return False, lerr or yerr or "Missing LICENSE or agents/openai.yaml"
        lic_ok = len(lic.encode("utf-8")) >= 500 and "MIT" in lic
        yml_ok = all(k in yml for k in ("display_name", "icon_small", "icon_large", "policy"))
        return (lic_ok and yml_ok, f"license_MIT={lic_ok}, openai_yaml_keys={yml_ok}")

    c.check("T1-F04-02", 1, "F4", "LICENSE and agents/openai.yaml exist and are well-formed", _f04_02)

    def _f04_03() -> tuple[bool, str]:
        png_p = s3_dir / "assets" / "swiftui-pro-icon.png"
        svg_p = s3_dir / "assets" / "swiftui-pro-icon.svg"
        if not png_p.is_file() or not svg_p.is_file():
            return False, f"png={png_p.is_file()}, svg={svg_p.is_file()}"
        raw_png = png_p.read_bytes()
        png_ok = raw_png.startswith(b"\x89PNG\r\n\x1a\n") and b"IHDR" in raw_png[:24]
        svg_txt, serr = read_utf8_strict(svg_p)
        if svg_txt is None:
            return False, serr or "Invalid SVG UTF-8"
        svg_root = ET.fromstring(svg_txt)
        svg_ok = svg_root.tag.split("}")[-1] == "svg"
        return (png_ok and svg_ok, f"png_sig={png_ok} ({len(raw_png)}B), svg_xml={svg_ok}")

    c.check("T1-F04-03", 1, "F4", "Bundled assets swiftui-pro-icon.png and swiftui-pro-icon.svg are valid", _f04_03)

    def _f04_04() -> tuple[bool, str]:
        bad: list[str] = []
        for fn in SWIFTUI_PRO_REFS:
            txt, err = read_utf8_strict(s3_dir / "references" / fn)
            if txt is None or len(txt.encode("utf-8")) < 400:
                bad.append(f"{fn} ({err or 'too small'})")
        return (not bad, "All 12 references/*.md verified (>=400B)" if not bad else f"Issues: {bad}")

    c.check("T1-F04-04", 1, "F4", "All 12 required swiftui-pro references/*.md exist and are substantive", _f04_04)

    def _f04_05() -> tuple[bool, str]:
        parts = []
        for rel in ("SKILL.md", "references/data.md", "references/navigation.md", "references/api.md", "references/swift.md", "references/accessibility.md"):
            t, _ = read_utf8_strict(s3_dir / rel)
            if t:
                parts.append(t)
        comb = "\n".join(parts)
        hits = {
            "Observable": "@Observable" in comb,
            "NavigationStack": "NavigationStack" in comb,
            "foregroundStyle": "foregroundStyle" in comb,
            "DynamicType_or_VoiceOver": bool(re.search(r"Dynamic Type|VoiceOver", comb, re.I)),
            "async_await": bool(re.search(r"\basync\b", comb)),
        }
        return (all(hits.values()), f"guidance_hits={hits}")

    c.check("T1-F04-05", 1, "F4", "Modern SwiftUI & Swift 6+ guidance present across SKILL.md & references", _f04_05)

    # --- F21: E2E Verification Suite & Final Chinese Report Metadata Readiness (5 checks) ---
    def _f21_01() -> tuple[bool, str]:
        txt, err = read_utf8_strict(root / "TEST_INFRA.md")
        if txt is None:
            return False, err or "Missing TEST_INFRA.md"
        req = ("Tier 1", "Tier 2", "Tier 3", "Tier 4", "F1", "F21", "run_e2e_suite.py")
        miss = [k for k in req if k not in txt]
        ok = len(txt.encode("utf-8")) >= 2000 and not miss
        return ok, f"TEST_INFRA.md bytes={len(txt.encode('utf-8'))}, missing={miss}"

    c.check("T1-F21-01", 1, "F21", "TEST_INFRA.md exists and documents 4-tier matrix across F1-F21", _f21_01)

    def _f21_02() -> tuple[bool, str]:
        txt, err = read_utf8_strict(root / "verification" / "run_e2e_suite.py")
        if txt is None:
            return False, err or "Missing run_e2e_suite.py"
        flags = [fl for fl in ("--root", "--tier", "--json", "--self-test") if fl not in txt]
        return (not flags, "All 4 CLI flags defined" if not flags else f"Missing flags: {flags}")

    c.check("T1-F21-02", 1, "F21", "verification/run_e2e_suite.py entrypoint exposes required CLI flags", _f21_02)

    def _f21_03() -> tuple[bool, str]:
        p_txt, _ = read_utf8_strict(root / "PROJECT.md")
        d_txt, _ = read_utf8_strict(root / "docs" / "DESIGN_PLAN_ZH.md")
        if not p_txt or not d_txt:
            return False, "Missing PROJECT.md or docs/DESIGN_PLAN_ZH.md"
        req = (
            "agent_study",
            "swift-software-engineering",
            "swiftui-design-skill",
            "swiftui-pro",
            "haskell-learning-iphone",
            "SwiftUI-Agent-Skill",
        )
        miss_p = [k for k in req if k.lower() not in p_txt.lower()]
        miss_d = [k for k in req if k.lower() not in d_txt.lower()]
        return (not miss_p and not miss_d, f"miss_project={miss_p}, miss_design_plan={miss_d}")

    c.check("T1-F21-03", 1, "F21", "Final Reply Metadata P16a — project name & 3 skill paths/sources documented", _f21_03)

    def _f21_04() -> tuple[bool, str]:
        d_txt, err = read_utf8_strict(root / "docs" / "DESIGN_PLAN_ZH.md")
        if not d_txt:
            return False, err or "Missing DESIGN_PLAN_ZH.md"
        cited_files = [rel.split("/")[-1] for rel in REQUIRED_DESIGN_FILES]
        uncited = [f for f in cited_files if f not in d_txt]
        missing_disk = [rel for rel in REQUIRED_DESIGN_FILES if not (root / "design" / rel).is_file()]
        return (
            not uncited and not missing_disk,
            f"uncited_in_plan={uncited}, missing_on_disk={missing_disk}",
        )

    c.check("T1-F21-04", 1, "F21", "Final Reply Metadata P15/P16b — Chinese plan & all 12 design paths documented and exist", _f21_04)

    def _f21_05() -> tuple[bool, str]:
        vdir = root / "verification"
        py_files = sorted(vdir.glob("*.py")) if vdir.is_dir() else []
        if not py_files:
            return False, "No verification/*.py files found"
        oversized: list[str] = []
        for pf in py_files:
            src, err = read_utf8_strict(pf)
            if src is None:
                return False, err or f"Unreadable {pf.name}"
            ast.parse(src, filename=str(pf))
            lc = len(src.splitlines())
            if lc >= 450:
                oversized.append(f"{pf.name}({lc}L)")
        return (
            not oversized,
            f"Verified {len(py_files)} modules all parse via ast.parse and < 450L (oversized={oversized})",
        )

    c.check("T1-F21-05", 1, "F21", "All verification/*.py modules parse cleanly via ast and stay < 450 lines", _f21_05)
