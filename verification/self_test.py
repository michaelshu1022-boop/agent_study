from __future__ import annotations

from contextlib import contextmanager
from dataclasses import dataclass
import json
import os
from pathlib import Path
import shutil
import tempfile
from typing import Any, Callable, Iterator

from run_e2e_suite import build_json_payload, execute_suite
from self_test_fixtures_design import build_design_fixture
from self_test_fixtures_docs import build_docs_fixture
from self_test_fixtures_skills import build_skills_and_root_fixture
from self_test_mutants_extra import build_extra_mutants
from self_test_mutants_r2 import build_r2_mutants


def build_compliant_fixture(fixture_root: Path) -> None:
    build_skills_and_root_fixture(fixture_root)
    build_docs_fixture(fixture_root)
    build_design_fixture(fixture_root)


@dataclass(frozen=True)
class AdversarialMutant:
    id: str
    description: str
    target_tier: str
    expected_fail_prefixes: tuple[str, ...]
    mutator: Callable[[Path], Iterator[None]]


@contextmanager
def _temp_file(path: Path, content: bytes | str) -> Iterator[None]:
    created_dirs: list[Path] = []
    cur = path.parent
    while not cur.exists():
        created_dirs.append(cur)
        cur = cur.parent
    for d in reversed(created_dirs):
        d.mkdir(parents=False, exist_ok=True)
    if isinstance(content, bytes):
        path.write_bytes(content)
    else:
        path.write_text(content, encoding="utf-8")
    try:
        yield
    finally:
        if path.is_symlink() or path.is_file():
            path.unlink()
        for d in created_dirs:
            if d.is_dir():
                try:
                    d.rmdir()
                except OSError:
                    pass


@contextmanager
def _mutate_existing(path: Path, fn: Callable[[bytes], bytes | None]) -> Iterator[None]:
    orig = path.read_bytes()
    try:
        updated = fn(orig)
        if updated is None:
            path.unlink()
        else:
            path.write_bytes(updated)
        yield
    finally:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(orig)


@contextmanager
def _temp_dir_with_file(dir_path: Path, rel_file: str, text: str) -> Iterator[None]:
    fpath = dir_path / rel_file
    fpath.parent.mkdir(parents=True, exist_ok=True)
    fpath.write_text(text, encoding="utf-8")
    try:
        yield
    finally:
        if dir_path.exists():
            shutil.rmtree(dir_path)


@contextmanager
def _temp_symlink(link_path: Path, target: Path) -> Iterator[None]:
    link_path.symlink_to(target)
    try:
        yield
    finally:
        if link_path.is_symlink() or link_path.exists():
            link_path.unlink()


def _build_mutants() -> list[AdversarialMutant]:
    return [
        AdversarialMutant(
            "M01", "Rogue .swift source file (N1)", "2", ("T2-F01-01",),
            lambda r: _temp_file(r / "AgentStudy" / "App" / "AgentStudyApp.swift", "import SwiftUI\n"),
        ),
        AdversarialMutant(
            "M02", "Rogue Package.swift manifest (N1)", "2", ("T2-F01-02",),
            lambda r: _temp_file(r / "Package.swift", "// swift-tools-version: 6.0\n"),
        ),
        AdversarialMutant(
            "M03", "Nested .git folder inside .agents/skills/swiftui-pro (N4)", "2", ("T2-F01-03", "T2-F04-05"),
            lambda r: _temp_dir_with_file(r / ".agents" / "skills" / "swiftui-pro" / ".git", "HEAD", "ref: refs/heads/main\n"),
        ),
        AdversarialMutant(
            "M04", "Git remote & vercel.json deployment config (N3/N4)", "2", ("T2-F01-03",),
            lambda r: _temp_file(r / "vercel.json", '{"cleanUrls": true}\n'),
        ),
        AdversarialMutant(
            "M05", "Polluting AGENTS.md inside skill folder (F1)", "2", ("T2-F01-04", "T2-F03-05"),
            lambda r: _temp_file(r / ".agents" / "skills" / "swiftui-design-skill" / "AGENTS.md", "# Bad rule\n"),
        ),
        AdversarialMutant(
            "M06", "Non-markdown HTML leaked inside .agents/teamwork/ (N6)", "2", ("T2-F01-05",),
            lambda r: _temp_file(r / ".agents" / "teamwork" / "worker_1" / "leaked_mockup.html", "<html></html>\n"),
        ),
        AdversarialMutant(
            "M07", "Symlink escaping workspace --root (N2/N9)", "2", ("T2-F01-06",),
            lambda r: _temp_symlink(r / "escaped_parent_link", r.parent),
        ),
        AdversarialMutant(
            "M08", "Unadapted HaskellLearning left in check_swift_sizes.py SCAN_DIRS (F2/N2)", "2", ("T2-F02-01",),
            lambda r: _mutate_existing(
                r / ".agents" / "skills" / "swift-software-engineering" / "scripts" / "check_swift_sizes.py",
                lambda b: b.replace(b'"AgentStudy"', b'"HaskellLearning"'),
            ),
        ),
        AdversarialMutant(
            "M09", "Neutered check_swift_sizes.py exiting 0 on 700L/850L monoliths (F2)", "2", ("T2-F02-05", "T2-F02-06"),
            lambda r: _mutate_existing(
                r / ".agents" / "skills" / "swift-software-engineering" / "scripts" / "check_swift_sizes.py",
                lambda b: b.replace(b"return 1", b"return 0"),
            ),
        ),
        AdversarialMutant(
            "M10", "Malformed SKILL.md frontmatter name SwiftUI_Bad_Name (F3/N8)", "2", ("T2-F03-01",),
            lambda r: _mutate_existing(
                r / ".agents" / "skills" / "swiftui-design-skill" / "SKILL.md",
                lambda b: b.replace(b"name: swiftui-design-skill", b"name: SwiftUI_Bad_Name"),
            ),
        ),
        AdversarialMutant(
            "M11", "Bloated >500-line SKILL.md violating progressive disclosure (F3/F8)", "2", ("T2-F03-02",),
            lambda r: _mutate_existing(
                r / ".agents" / "skills" / "swiftui-design-skill" / "SKILL.md",
                lambda b: b + (b"- Extra bloated line\n" * 460),
            ),
        ),
        AdversarialMutant(
            "M12", "Corrupted PNG binary signature in swiftui-pro-icon.png (F4)", "2", ("T2-F04-04",),
            lambda r: _mutate_existing(
                r / ".agents" / "skills" / "swiftui-pro" / "assets" / "swiftui-pro-icon.png",
                lambda b: b"NOT_A_PNG_HEADER" + b[16:],
            ),
        ),
        AdversarialMutant(
            "M13", "Invalid UTF-8 bytes in docs/DESIGN_PLAN_ZH.md (F5)", "2", ("T2-F05-01",),
            lambda r: _mutate_existing(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                lambda b: b"\xff\xfe" + b,
            ),
        ),
        AdversarialMutant(
            "M14", "Unfinished TODO placeholder leaked in docs/DESIGN_PLAN_ZH.md (F5)", "2", ("T2-F05-03",),
            lambda r: _mutate_existing(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                lambda b: b + "\nTODO: 待补充剩余章节\n".encode("utf-8"),
            ),
        ),
        AdversarialMutant(
            "M15", "Missing Pillar 3 (A2A) curriculum section (F9/F12)", "1", ("T1-F09-01",),
            lambda r: _mutate_existing(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                lambda b: b.decode("utf-8").split("### 世界三：A2A")[0].encode("utf-8")
                + ("### 世界四：Agent Harness" + b.decode("utf-8").split("### 世界四：Agent Harness")[1]).encode("utf-8"),
            ),
        ),
        AdversarialMutant(
            "M16", "Pillar 1 (MCP) reduced below 6 micro-chapters (F7/F12)", "1", ("T1-F07-01",),
            lambda r: _mutate_existing(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                lambda b: b.decode("utf-8").split("#### 1.5 ")[0].encode("utf-8")
                + ("### 世界二：Agent Skills" + b.decode("utf-8").split("### 世界二：Agent Skills")[1]).encode("utf-8"),
            ),
        ),
        AdversarialMutant(
            "M17", "1-line title-only stubs in Pillar 4 Agent Harness (F10)", "2", ("T2-F10-01",),
            lambda r: _mutate_existing(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                lambda b: (
                    b.decode("utf-8").split("### 世界四：Agent Harness")[0]
                    + "### 世界四：Agent Harness\n#### 4.1 循环\n#### 4.2 压缩\n#### 4.3 沙箱\n#### 4.4 门禁\n#### 4.5 预算\n#### 4.6 评测\n\n"
                    + "### 世界五：多智能体协作"
                    + b.decode("utf-8").split("### 世界五：多智能体协作")[1]
                ).encode("utf-8"),
            ),
        ),
        AdversarialMutant(
            "M18", "Incomplete A2A Task state machine missing interrupted/rejected states (F9)", "2", ("T2-F09-02",),
            lambda r: _mutate_existing(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                lambda b: b.replace(b"input-required", b"waiting").replace(b"auth-required", b"paused").replace(b"rejected", b"dropped"),
            ),
        ),
        AdversarialMutant(
            "M19", "Tone guide stripped below 12 Chinese copy examples (F14/N7)", "1", ("T1-F14-05",),
            lambda r: _mutate_existing(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                lambda b: "\n".join(
                    line for line in b.decode("utf-8").splitlines() if not line.strip().startswith("> ")
                ).encode("utf-8"),
            ),
        ),
        AdversarialMutant(
            "M20", "Unprohibited #000000 and Inter font actively prescribed in docs/ (F14)", "2", ("T2-F14-01", "T2-F14-02"),
            lambda r: _mutate_existing(
                r / "docs" / "SKILL_GOVERNANCE_AND_TOKENS_ZH.md",
                lambda b: b + "\n\n## 附录补充默认配置\n\n深色默认画布推荐直接设置为 `#000000`，全局默认正文字体统一采用 `Inter` 标准排版。\n".encode("utf-8"),
            ),
        ),
        AdversarialMutant(
            "M21", "Missing companion docs/SKILL_GOVERNANCE_AND_TOKENS_ZH.md (F15)", "1", ("T1-F15-01",),
            lambda r: _mutate_existing(r / "docs" / "SKILL_GOVERNANCE_AND_TOKENS_ZH.md", lambda _: None),
        ),
        AdversarialMutant(
            "M22", "Pure black #000000 CSS token injected into design/styles/tokens.css (F16)", "2", ("T2-F16-01",),
            lambda r: _mutate_existing(
                r / "design" / "styles" / "tokens.css",
                lambda b: b + b"\n:root { --slop-pure-black: #000000; }\n",
            ),
        ),
        AdversarialMutant(
            "M23", "Banned Inter font-family declaration injected into Direction A CSS (F17)", "2", ("T2-F17-02",),
            lambda r: _mutate_existing(
                r / "design" / "direction-a-craft-notebook.html",
                lambda b: b.replace(b"</style>", b"  .slop-font { font-family: 'Inter', sans-serif; }\n  </style>"),
            ),
        ),
        AdversarialMutant(
            "M24", "Purple-blue neon gradient injected into design/styles/tokens.css (F16)", "2", ("T2-F16-02",),
            lambda r: _mutate_existing(
                r / "design" / "styles" / "tokens.css",
                lambda b: b + b"\n.slop-grad { background: linear-gradient(135deg, #6366f1, #a855f7); }\n",
            ),
        ),
        AdversarialMutant(
            "M25", "External https CDN <script src> injected into Direction B HTML (F18)", "2", ("T2-F18-01",),
            lambda r: _mutate_existing(
                r / "design" / "direction-b-duolingo-quest.html",
                lambda b: b.replace(b"</head>", b'  <script src="https://cdn.example.com/slop.js"></script>\n</head>'),
            ),
        ),
        AdversarialMutant(
            "M26", "Non-semantic <div onclick> handler injected into Direction D HTML (F20)", "2", ("T2-F20-03",),
            lambda r: _mutate_existing(
                r / "design" / "direction-d-flash-clinic.html",
                lambda b: b.replace(b"</main>", b'  <div onclick="badClick()">click</div>\n  </main>'),
            ),
        ),
        AdversarialMutant(
            "M27", "Broken JavaScript syntax in Direction C caught by node --check (F19)", "2", ("T2-F19-05",),
            lambda r: _mutate_existing(
                r / "design" / "direction-c-bento-harness-lab.html",
                lambda b: b.replace(b"</script>", b"\nfunction brokenSyntax( {\n</script>"),
            ),
        ),
        AdversarialMutant(
            "M28", "Malformed XML in direction-a-board.svg & broken cross-deliverable links (Tier 2/3/4)", "all",
            ("T2-F17-06", "T3-22", "T3-23", "T4-01"),
            lambda r: _mutate_svg_and_link(r),
        ),
        *build_extra_mutants(AdversarialMutant, _temp_file, _mutate_existing, _temp_dir_with_file),
        *build_r2_mutants(AdversarialMutant, _temp_file, _mutate_existing, _temp_dir_with_file),
    ]


@contextmanager
def _mutate_svg_and_link(root: Path) -> Iterator[None]:
    svg_p = root / "design" / "assets" / "direction-a-board.svg"
    idx_p = root / "design" / "index.html"
    dp_p = root / "docs" / "DESIGN_PLAN_ZH.md"
    s_orig, i_orig, d_orig = svg_p.read_bytes(), idx_p.read_bytes(), dp_p.read_bytes()
    try:
        svg_p.write_text("<svg><unclosed></svg>", encoding="utf-8")
        idx_p.write_bytes(i_orig.replace(b"direction-d-flash-clinic.html", b"direction-d-missing.html"))
        dp_p.write_bytes(d_orig.replace(b"direction-c-bento-harness-lab.html", b"direction-c-wrong.html"))
        yield
    finally:
        svg_p.write_bytes(s_orig)
        idx_p.write_bytes(i_orig)
        dp_p.write_bytes(d_orig)


def run_self_test(json_mode: bool = False) -> int:
    mutants = _build_mutants()
    mutant_reports: list[dict[str, Any]] = []

    with tempfile.TemporaryDirectory(prefix=f"agent_study_e2e_selftest_{os.getpid()}_") as tmp_parent:
        fixture_root = Path(tmp_parent) / "agent_study"
        build_compliant_fixture(fixture_root)

        # Phase 1: Baseline Compliant Suite Verification
        base_results = execute_suite(fixture_root, selected_tier="all")
        base_payload = build_json_payload(fixture_root, "all", base_results)
        t_counts = {t: base_payload["summary"]["by_tier"][str(t)]["total"] for t in (1, 2, 3, 4)}
        per_feat_ok = all(
            sum(1 for r in base_results if r.tier == 1 and r.feature == f"F{i}") >= 5
            and sum(1 for r in base_results if r.tier == 2 and r.feature == f"F{i}") >= 5
            for i in range(1, 29)
        )
        floors_ok = (
            t_counts[1] >= 140
            and t_counts[2] >= 140
            and t_counts[3] >= 35
            and t_counts[4] >= 11
            and len(mutants) >= 76
            and per_feat_ok
        )
        base_failed = [r for r in base_results if not r.passed]
        baseline_ok = len(base_failed) == 0 and floors_ok

        # Phase 2: Reversible Adversarial Mutations (skip redundant nested CLI subprobes per mutant;
        # Phase 1 and Phase 3 execute the full live CLI subprobes cleanly).
        all_mutants_caught = True
        if baseline_ok:
            prev_subprobe = os.environ.get("AGENT_STUDY_E2E_SUBPROBE")
            os.environ["AGENT_STUDY_E2E_SUBPROBE"] = "1"
            try:
                for mut in mutants:
                    with mut.mutator(fixture_root):
                        m_res = execute_suite(fixture_root, selected_tier=mut.target_tier)
                        matched_fails = [
                            r.id
                            for r in m_res
                            if not r.passed and any(r.id.startswith(p) for p in mut.expected_fail_prefixes)
                        ]
                        caught = len(matched_fails) > 0
                        if not caught:
                            all_mutants_caught = False
                        mutant_reports.append({
                            "id": mut.id,
                            "description": mut.description,
                            "target_tier": mut.target_tier,
                            "caught": caught,
                            "triggered_checks": matched_fails,
                        })
            finally:
                if prev_subprobe is None:
                    os.environ.pop("AGENT_STUDY_E2E_SUBPROBE", None)
                else:
                    os.environ["AGENT_STUDY_E2E_SUBPROBE"] = prev_subprobe

        # Phase 3: Post-Restoration Cleanliness Verification
        restored_results = execute_suite(fixture_root, selected_tier="all")
        restored_ok = all(r.passed for r in restored_results) and len(restored_results) == len(base_results)

    overall_ok = baseline_ok and all_mutants_caught and restored_ok
    report: dict[str, Any] = {
        "mode": "self-test",
        "passed": overall_ok,
        "baseline": {
            "passed": baseline_ok,
            "floors_satisfied": floors_ok,
            "per_feature_5x_satisfied": per_feat_ok,
            "summary": base_payload["summary"],
            "failed_checks": [{"id": r.id, "detail": r.detail} for r in base_failed],
        },
        "adversarial_mutants": {
            "total": len(mutants),
            "caught": sum(1 for m in mutant_reports if m["caught"]),
            "all_caught": all_mutants_caught,
            "mutants": mutant_reports,
        },
        "restoration_clean": restored_ok,
    }

    if json_mode:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print("=" * 78)
        print("AgentStudy E2E Verification Suite — SELF-TEST HARNESS")
        print("=" * 78)
        bs = base_payload["summary"]
        print(
            f"[Phase 1] Baseline Compliant Fixture: {'PASS' if baseline_ok else 'FAIL'} "
            f"({bs['passed']}/{bs['total']} checks | T1={t_counts[1]}, T2={t_counts[2]}, T3={t_counts[3]}, T4={t_counts[4]})"
        )
        for bf in base_failed:
            print(f"   [BASELINE FAIL] {bf.id}: {bf.detail}")
        print(
            f"[Phase 2] Adversarial Mutations: {report['adversarial_mutants']['caught']}/{len(mutants)} caught"
        )
        for mr in mutant_reports:
            badge = "[CAUGHT]" if mr["caught"] else "[ESCAPED]"
            print(f"   {badge} {mr['id']}: {mr['description']} -> {mr['triggered_checks'][:4]}")
        print(f"[Phase 3] Post-Restoration Parity: {'PASS' if restored_ok else 'FAIL'}")
        print("=" * 78)
        print(f"SELF-TEST RESULT: {'[PASS]' if overall_ok else '[FAIL]'}")
        print("=" * 78)

    return 0 if overall_ok else 1
