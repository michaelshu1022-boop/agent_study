from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import re
from typing import Any

from models import CheckResult, SuiteCollector, read_utf8_strict

ALL_FEATURES: tuple[str, ...] = tuple(f"F{i:02d}" for i in range(1, 17))


@dataclass(frozen=True)
class WorldSpec:
    number: int
    pillar: str
    title: str
    filename: str
    card_start: int
    card_end: int
    act: int


WORLD_SPECS: tuple[WorldSpec, ...] = (
    WorldSpec(1, "mcp", "MCP 插排岛", "mcp.json", 1, 7, 1),
    WorldSpec(2, "skills", "Skills 秘籍阁", "skills.json", 8, 14, 1),
    WorldSpec(3, "a2a", "A2A 外交部", "a2a.json", 15, 21, 1),
    WorldSpec(4, "agent-harness", "Harness 钢铁笼", "agent-harness.json", 22, 28, 2),
    WorldSpec(5, "multi-agent", "多智能体特战队", "multi-agent.json", 29, 35, 2),
    WorldSpec(6, "frontier-topics", "前沿无人区", "frontier-topics.json", 36, 42, 2),
    WorldSpec(7, "react-loop-langgraph", "循环与图引擎岛", "react-loop-langgraph.json", 43, 49, 3),
    WorldSpec(8, "pi-deepseek-harness", "极简与推理外骨骼", "pi-deepseek-harness.json", 50, 56, 3),
    WorldSpec(9, "career-interview-arena", "就业实战演武场", "career-interview-arena.json", 57, 63, 3),
)

WORLD_BY_PILLAR: dict[str, WorldSpec] = {w.pillar: w for w in WORLD_SPECS}
ACT_WORLDS: dict[int, tuple[WorldSpec, ...]] = {
    act: tuple(w for w in WORLD_SPECS if w.act == act) for act in (1, 2, 3)
}

EXPECTED_CURRICULUM_JSONS: tuple[str, ...] = (
    "curriculum-manifest.json",
    "flashcards.json",
    *(w.filename for w in WORLD_SPECS),
)

CANONICAL_TAGS: frozenset[str] = frozenset(
    {
        "#协议抓包",
        "#安全防毒",
        "#状态机铁律",
        "#架构选型",
        "#循环工程",
        "#状态图排雷",
        "#极简外骨骼",
        "#推理缓存",
        "#求职面试",
    }
)

CANONICAL_ARCHETYPES: frozenset[str] = frozenset(
    {
        "packet_assembly",
        "toxic_line_hunt",
        "protocol_routing_stepper",
        "guard_switch_replay",
        "clinic_triage",
    }
)

REQUIRED_EVOLUTION_CODES: frozenset[str] = frozenset(
    {
        "1.4",
        "1.6",
        "3.2",
        "6.6",
        "6.7",
        "7.1",
        "7.5",
        "7.6",
        "7.7",
        "8.1",
        "8.3",
        "8.5",
        "8.7",
    }
)

ACT_EVOLUTION_CODES: dict[int, frozenset[str]] = {
    1: frozenset({"1.4", "1.6", "3.2"}),
    2: frozenset({"6.6", "6.7"}),
    3: frozenset({"7.1", "7.5", "7.6", "7.7", "8.1", "8.3", "8.5", "8.7"}),
}

BROKEN_MANIFEST_KEYWORDS: frozenset[str] = frozenset(
    {
        "vs",
        "true",
        "MB",
        "Pass",
        "Token/",
        "career-interview-arena",
        "well-known/agent-card.json",
        "agents/teamwork/",
    }
)

ALLOWED_TRAILING_SLASH_KEYWORDS: frozenset[str] = frozenset(
    {
        "scripts/",
        ".agents/teamwork/",
        ".agents/skills/",
        "references/",
        "assets/",
    }
)

BANNED_CHINESE_COPY: tuple[str, ...] = (
    "赋能",
    "抓手",
    "很遗憾",
    "值得注意的是",
    "释放潜能",
    "闭环生态",
)

BANNED_MEDICAL_COPY_RE = re.compile(r"急[诊症]室?")
BANNED_PLACEHOLDERS_RE = re.compile(r"\b(?:TODO|FIXME|TBD)\b|(?i:\bLorem(?:\s+ipsum)?\b)|占位")
STALE_ROUND1_RE = re.compile(r"(?:36\s*节|六大世界|6\s*大世界)")
FAKE_CLAIMS_RE = re.compile(r"(?:100,000\+|99\.99%|百万开发者|全网第一)")
WORLD08_DRIFT = "极简与推理外骨骼岛"

APP_GROUP_ID = "group.com.michaelshu.agentstudy"
FLASHCARDS_MAX_BYTES = 20_480
WIDGET_SNAPSHOT_MAX_BYTES = 16_384

REQUIRED_DESIGN_26: tuple[str, ...] = (
    "design/index.html",
    "design/styles/tokens.css",
    "design/direction-a-craft-notebook.html",
    "design/direction-b-duolingo-quest.html",
    "design/direction-c-bento-harness-lab.html",
    "design/direction-d-flash-clinic.html",
    "design/direction-e-widgets-island-lottie.html",
    "design/assets/direction-a-board.svg",
    "design/assets/direction-b-board.svg",
    "design/assets/direction-c-board.svg",
    "design/assets/direction-d-board.svg",
    "design/assets/direction-e-board.svg",
    "design/ui-layout-icons-reference-bplus.html",
    "design/assets/agent-study-ui-layout-icons-reference.png",
    "design/style-01-hardware-patchbay.html",
    "design/assets/style-01-hardware-patchbay.png",
    "design/style-02-playful-bot-circuit.html",
    "design/assets/style-02-playful-bot-circuit.png",
    "design/style-03-editorial-atelier.html",
    "design/assets/style-03-editorial-atelier.png",
    "design/style-arc-raycast.html",
    "design/assets/style-arc-raycast.png",
    "design/style-nb-not-boring.html",
    "design/assets/style-nb-not-boring.png",
    "design/style-neo-zine.html",
    "design/assets/style-neo-zine.png",
)

REQUIRED_SKILLS: tuple[str, ...] = (
    "swift-software-engineering",
    "swiftui-design-skill",
    "swiftui-pro",
)

REQUIRED_COLORSETS: tuple[str, ...] = (
    "AccentColor",
    "AccentTerracotta",
    "BorderHairline",
    "CanvasPrimary",
    "InkPrimary",
    "InkSecondary",
    "Space01MCPAccent",
    "Space01MCPEnd",
    "Space01MCPStart",
    "Space02SkillsAccent",
    "Space02SkillsEnd",
    "Space02SkillsStart",
    "Space03A2AAccent",
    "Space03A2AEnd",
    "Space03A2AStart",
    "Space04HarnessAccent",
    "Space04HarnessEnd",
    "Space04HarnessStart",
    "Space05MultiAgentAccent",
    "Space05MultiAgentEnd",
    "Space05MultiAgentStart",
    "Space06FrontierAccent",
    "Space06FrontierEnd",
    "Space06FrontierStart",
    "Space07LangGraphAccent",
    "Space07LangGraphEnd",
    "Space07LangGraphStart",
    "Space08PiDeepSeekAccent",
    "Space08PiDeepSeekEnd",
    "Space08PiDeepSeekStart",
    "Space09CareerAccent",
    "Space09CareerEnd",
    "Space09CareerStart",
    "StatusFault",
    "StatusVerified",
    "StatusWarning",
    "SurfaceCard",
    "SurfaceInset",
)

WIDGET_ALLOWLIST_PATHS: tuple[str, ...] = (
    "AgentStudyWidget",
    "AgentStudy/SharedDesignTokens",
    "AgentStudy/Models/PillarID.swift",
    "AgentStudy/Models/FlashcardItem.swift",
    "AgentStudy/Models/StudySessionAttributes.swift",
    "AgentStudy/Models/WidgetSnapshotModels.swift",
    "AgentStudy/Models/WidgetAppIntents.swift",
    "AgentStudy/Resources/Assets.xcassets",
    "AgentStudy/Resources/Curriculum/flashcards.json",
)

WIDGET_ALLOWED_MODEL_FILES: frozenset[str] = frozenset(
    {
        "AgentStudy/Models/PillarID.swift",
        "AgentStudy/Models/FlashcardItem.swift",
        "AgentStudy/Models/StudySessionAttributes.swift",
        "AgentStudy/Models/WidgetSnapshotModels.swift",
        "AgentStudy/Models/WidgetAppIntents.swift",
    }
)

WIDGET_ALLOWED_MODEL_SYMBOLS: frozenset[str] = frozenset(
    {
        "PillarID",
        "FlashcardItem",
        "StudySessionAttributes",
        "StudySessionPayload",
        "StudySessionProgressState",
        "StudyActivityWorkflow",
        "WidgetStudySnapshot",
        "SharedWidgetSnapshotStore",
        "FlipDailyCardIntent",
        "NextFlashcardIntent",
    }
)

REQUIRED_TEST_FILES: tuple[str, ...] = (
    "ActivityPayloadBudgetTests.swift",
    "CurriculumManifestTests.swift",
    "PillarSpaceTokenTests.swift",
    "ProgressPersistenceTests.swift",
    "InteractiveLabEngineTests.swift",
    "AllCurriculumDecodingTests.swift",
    "CraftVaultSearchTests.swift",
)


def list_swift_files(root: Path, subdirs: tuple[str, ...] = ("AgentStudy", "AgentStudyWidget", "Tests")) -> list[Path]:
    found: list[Path] = []
    for sub in subdirs:
        base = root / sub
        if base.is_dir():
            for p in sorted(base.rglob("*.swift")):
                if p.is_file():
                    found.append(p)
    return found


def rel_posix(path: Path, root: Path) -> str:
    try:
        return path.resolve().relative_to(root.resolve()).as_posix()
    except ValueError:
        return path.as_posix()


def read_cached_text(collector: SuiteCollector, path: Path) -> tuple[str | None, str | None]:
    cache: dict[Path, tuple[str | None, str | None]] = collector.cache.setdefault("_text_cache", {})
    if path not in cache:
        cache[path] = read_utf8_strict(path)
    return cache[path]


__all__ = [
    "ALL_FEATURES",
    "WorldSpec",
    "WORLD_SPECS",
    "WORLD_BY_PILLAR",
    "ACT_WORLDS",
    "EXPECTED_CURRICULUM_JSONS",
    "CANONICAL_TAGS",
    "CANONICAL_ARCHETYPES",
    "REQUIRED_EVOLUTION_CODES",
    "ACT_EVOLUTION_CODES",
    "BROKEN_MANIFEST_KEYWORDS",
    "ALLOWED_TRAILING_SLASH_KEYWORDS",
    "BANNED_CHINESE_COPY",
    "BANNED_MEDICAL_COPY_RE",
    "BANNED_PLACEHOLDERS_RE",
    "STALE_ROUND1_RE",
    "FAKE_CLAIMS_RE",
    "WORLD08_DRIFT",
    "APP_GROUP_ID",
    "FLASHCARDS_MAX_BYTES",
    "WIDGET_SNAPSHOT_MAX_BYTES",
    "REQUIRED_DESIGN_26",
    "REQUIRED_SKILLS",
    "REQUIRED_COLORSETS",
    "WIDGET_ALLOWLIST_PATHS",
    "WIDGET_ALLOWED_MODEL_FILES",
    "WIDGET_ALLOWED_MODEL_SYMBOLS",
    "REQUIRED_TEST_FILES",
    "CheckResult",
    "SuiteCollector",
    "read_utf8_strict",
    "list_swift_files",
    "rel_posix",
    "read_cached_text",
]
