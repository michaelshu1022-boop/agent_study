from __future__ import annotations

from contextlib import contextmanager
from dataclasses import dataclass
import json
from pathlib import Path
from typing import Callable, Iterator


@dataclass(frozen=True)
class AdversarialMutant:
    id: str
    description: str
    target_tier: str
    expected_fail_prefixes: tuple[str, ...]
    mutator: Callable[[Path], Iterator[None]]


@contextmanager
def _mutate_text(path: Path, transform: Callable[[str], str]) -> Iterator[None]:
    orig = path.read_text(encoding="utf-8")
    try:
        path.write_text(transform(orig), encoding="utf-8")
        yield
    finally:
        path.write_text(orig, encoding="utf-8")


@contextmanager
def _delete_file(path: Path) -> Iterator[None]:
    raw = path.read_bytes()
    try:
        path.unlink()
        yield
    finally:
        path.write_bytes(raw)


@contextmanager
def _create_file(path: Path, content: bytes | str) -> Iterator[None]:
    existed = path.exists()
    parent_existed = path.parent.exists()
    path.parent.mkdir(parents=True, exist_ok=True)
    try:
        if isinstance(content, bytes):
            path.write_bytes(content)
        else:
            path.write_text(content, encoding="utf-8")
        yield
    finally:
        if not existed and path.exists():
            path.unlink()
        if not parent_existed and path.parent.exists():
            try:
                path.parent.rmdir()
            except OSError:
                pass


@contextmanager
def _mutate_json(path: Path, transform: Callable[[object], object]) -> Iterator[None]:
    orig = path.read_text(encoding="utf-8")
    try:
        data = json.loads(orig)
        updated = transform(data)
        path.write_text(json.dumps(updated, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        yield
    finally:
        path.write_text(orig, encoding="utf-8")


def _m02_drop_evo76(data: object) -> object:
    assert isinstance(data, dict)
    for l in data["lessons"]:
        if l["code"] == "7.6":
            l["evolutionTip"] = None
    return data


def _m11_noisy_vs(data: object) -> object:
    assert isinstance(data, dict)
    data["worlds"][1]["chapters"][0]["keywords"].append("vs")
    return data


def _m12_revert_harness(data: object) -> object:
    assert isinstance(data, list)
    for fc in data:
        if fc["id"] == "fc-harness-loop":
            fc["chapterCode"] = "4.2"
    return data


def _m20_banned_copy(data: object) -> object:
    assert isinstance(data, dict)
    data["lessons"][0]["hookBlock"]["body"] += " 很遗憾 TODO 赋能。"
    return data


def _m23_title_mismatch(data: object) -> object:
    assert isinstance(data, dict)
    data["lessons"][0]["title"] = "被篡改的不一致标题"
    return data


def _m31_bloat_flashcards(data: object) -> object:
    assert isinstance(data, list)
    for i in range(90):
        data.append(
            {
                "id": f"fc-bloat-{i}",
                "pillar": "mcp",
                "chapterCode": "1.1",
                "prompt": "P" * 160,
                "takeaway": "T" * 160,
                "protocolHint": "MCP",
            }
        )
    return data


def _m32_oob_and_tag(data: object) -> object:
    assert isinstance(data, dict)
    data["lessons"][0]["quickCheck"]["correctIndex"] = 99
    data["lessons"][0]["tags"].append("#不存在标签")
    return data


def _m33_world08_drift(data: object) -> object:
    assert isinstance(data, dict)
    data["worldTitle"] = "极简与推理外骨骼岛"
    return data


def _m39_medical_copy_json(data: object) -> object:
    assert isinstance(data, dict)
    data["lessons"][0]["hookBlock"]["headline"] = "30 秒故障急诊：现场排雷"
    return data


def build_mutants() -> tuple[AdversarialMutant, ...]:
    return (
        AdversarialMutant(
            "M01", "Delete a2a.json (missing world JSON)", "all",
            ("T1-F06-01", "T1-F08-06", "T3-01", "T4-03"),
            lambda r: _delete_file(r / "AgentStudy/Resources/Curriculum/a2a.json"),
        ),
        AdversarialMutant(
            "M02", "Set evolutionTip=null on chapter 7.6 in react-loop-langgraph.json", "all",
            ("T1-F08-04", "T2-F08-04", "T3-24", "T4-03"),
            lambda r: _mutate_json(r / "AgentStudy/Resources/Curriculum/react-loop-langgraph.json", _m02_drop_evo76),
        ),
        AdversarialMutant(
            "M03", "Inject unguarded .glassEffect in PathMapScreenView.swift", "2",
            ("T2-F04-01",),
            lambda r: _mutate_text(r / "AgentStudy/Features/PathMap/PathMapScreenView.swift", lambda s: s.replace(".animation(", ".glassEffect(.regular, in: Capsule())\n.animation(")),
        ),
        AdversarialMutant(
            "M04", "Inject unguarded .toolbarVisibility in CompactTabShellView.swift", "2",
            ("T2-F04-02",),
            lambda r: _mutate_text(r / "AgentStudy/App/CompactTabShellView.swift", lambda s: s.replace(".adaptiveNavigationBarHidden()", ".toolbarVisibility(.hidden, for: .navigationBar)")),
        ),
        AdversarialMutant(
            "M05", "Remove explicit init( from ProtocolTraceDrawerView.swift", "all",
            ("T2-F15-03", "T4-10"),
            lambda r: _mutate_text(r / "AgentStudy/Features/MicroLesson/ProtocolTraceDrawerView.swift", lambda s: s.replace("init(drawer: ProtocolDrawerPayload) { self.drawer = drawer }", "")),
        ),
        AdversarialMutant(
            "M06", "Inject import UIKit into AgentStudyWidget/DailyFlashcardWidget.swift", "all",
            ("T2-F15-04", "T4-10"),
            lambda r: _mutate_text(r / "AgentStudyWidget/DailyFlashcardWidget.swift", lambda s: "import UIKit\n" + s),
        ),
        AdversarialMutant(
            "M07", "Inject import Lottie into MicroLessonRunnerView.swift", "all",
            ("T2-F15-05", "T4-10"),
            lambda r: _mutate_text(r / "AgentStudy/Features/MicroLesson/MicroLessonRunnerView.swift", lambda s: "import Lottie\n" + s),
        ),
        AdversarialMutant(
            "M08", "Inject Binding(get:set:) inside CompactTabShellView.swift", "2",
            ("T2-F05-02", "T2-F13-03"),
            lambda r: _mutate_text(r / "AgentStudy/App/CompactTabShellView.swift", lambda s: s.replace("$bindableState[pathFor: .pathMap]", "Binding(get: { [] }, set: { _ in })")),
        ),
        AdversarialMutant(
            "M09", "Pad PathMapScreenView.swift to 520 lines (> 500L redline)", "all",
            ("T2-F15-01", "T3-22", "T4-10"),
            lambda r: _mutate_text(r / "AgentStudy/Features/PathMap/PathMapScreenView.swift", lambda s: s + ("\n// pad\n" * 260)),
        ),
        AdversarialMutant(
            "M10", "Expand var body in VaultCardRowView.swift to 88 lines (> 80L)", "all",
            ("T2-F15-02", "T4-10"),
            lambda r: _mutate_text(r / "AgentStudy/Features/CraftDeck/VaultCardRowView.swift", lambda s: s.replace("CraftSurfaceCardView {", "CraftSurfaceCardView {\n" + ("\n" * 84))),
        ),
        AdversarialMutant(
            "M11", "Re-inject broken keyword 'vs' into curriculum-manifest.json", "all",
            ("T1-F06-05", "T2-F06-01", "T4-09"),
            lambda r: _mutate_json(r / "AgentStudy/Resources/Curriculum/curriculum-manifest.json", _m11_noisy_vs),
        ),
        AdversarialMutant(
            "M12", "Revert fc-harness-loop chapterCode from 4.4 to 4.2 in flashcards.json", "all",
            ("T1-F06-06", "T2-F06-03", "T4-09"),
            lambda r: _mutate_json(r / "AgentStudy/Resources/Curriculum/flashcards.json", _m12_revert_harness),
        ),
        AdversarialMutant(
            "M13", "Inject hardcoded % 12 into WidgetAppIntents.swift", "2",
            ("T2-F02-01",),
            lambda r: _mutate_text(r / "AgentStudy/Models/WidgetAppIntents.swift", lambda s: s.replace("% count", "% 12")),
        ),
        AdversarialMutant(
            "M14", "Inject hardcoded streakDays: Int = 12 into AppStateStore.swift", "all",
            ("T1-F05-03", "T2-F05-01", "T4-01"),
            lambda r: _mutate_text(r / "AgentStudy/Models/AppStateStore.swift", lambda s: s.replace("streakDays: Int = 0", "streakDays: Int = 12")),
        ),
        AdversarialMutant(
            "M15", "Break curly brace balance in CraftVaultStore.swift", "all",
            ("T1-F15-06", "T2-F15-10", "T4-10"),
            lambda r: _mutate_text(r / "AgentStudy/Features/CraftDeck/CraftVaultStore.swift", lambda s: s + "\nfunc broken() {\n"),
        ),
        AdversarialMutant(
            "M16", "Inject Color.black (#000000) into CraftVaultBrowserView.swift", "all",
            ("T2-F12-04", "T2-F15-07", "T4-08"),
            lambda r: _mutate_text(r / "AgentStudy/Features/CraftDeck/CraftVaultBrowserView.swift", lambda s: s.replace("ScrollView {", "ScrollView {\nColor.black")),
        ),
        AdversarialMutant(
            "M17", "Inject AnyView into PracticeArenaHostView.swift", "all",
            ("T2-F09-04", "T2-F15-07", "T4-08"),
            lambda r: _mutate_text(r / "AgentStudy/Features/PracticeLab/PracticeArenaHostView.swift", lambda s: s.replace("ToxicSchemaAuditorLabView()", "AnyView(ToxicSchemaAuditorLabView())")),
        ),
        AdversarialMutant(
            "M18", "Inject 4pt left accent bar Rectangle().frame(width: 4) into CraftHookAndConceptView.swift", "all",
            ("T2-F11-01", "T2-F15-07", "T4-08"),
            lambda r: _mutate_text(r / "AgentStudy/Features/MicroLesson/CraftHookAndConceptView.swift", lambda s: s.replace("Text(hook.headline)", "Rectangle().frame(width: 4)\nText(hook.headline)")),
        ),
        AdversarialMutant(
            "M19", "Inject Emoji UI icon into SteppingStoneNodeView.swift", "all",
            ("T2-F10-05", "T2-F15-07", "T4-08"),
            lambda r: _mutate_text(r / "AgentStudy/Features/PathMap/SteppingStoneNodeView.swift", lambda s: s.replace('Image(systemName: "checkmark.circle.fill")', 'Text("🔥")')),
        ),
        AdversarialMutant(
            "M20", "Inject banned Chinese copy & TODO into mcp.json", "all",
            ("T2-F06-06", "T2-F15-09", "T4-09"),
            lambda r: _mutate_json(r / "AgentStudy/Resources/Curriculum/mcp.json", _m20_banned_copy),
        ),
        AdversarialMutant(
            "M21", "Inject stale Round 1 count '36 节' into WorldHeaderBannerCardView.swift", "all",
            ("T2-F15-09", "T4-09"),
            lambda r: _mutate_text(r / "AgentStudy/Features/PathMap/WorldHeaderBannerCardView.swift", lambda s: s.replace('"进行中"', '"共 36 节微课"')),
        ),
        AdversarialMutant(
            "M22", "Re-create leftover AgentStudy/App/P0StageCanvasView.swift", "all",
            ("T2-F13-01", "T4-12"),
            lambda r: _create_file(r / "AgentStudy/App/P0StageCanvasView.swift", "import SwiftUI\nstruct P0StageCanvasView: View { var body: some View { Text(\"P0\") } }\n"),
        ),
        AdversarialMutant(
            "M23", "Mutate chapter 1.1 title in mcp.json to break manifest parity", "all",
            ("T1-F06-03", "T3-01", "T4-03"),
            lambda r: _mutate_json(r / "AgentStudy/Resources/Curriculum/mcp.json", _m23_title_mismatch),
        ),
        AdversarialMutant(
            "M24", "Weaken <= 16_384 payload cap to 65_536 in WidgetSnapshotModels.swift", "all",
            ("T2-F02-02", "T3-10"),
            lambda r: _mutate_text(r / "AgentStudy/Models/WidgetSnapshotModels.swift", lambda s: s.replace("16_384", "65_536")),
        ),
        AdversarialMutant(
            "M25", "Inject reverse DAG dependency (import SwiftUI + PathMapScreenView) in Services/", "all",
            ("T2-F03-04", "T2-F15-06", "T3-20", "T4-10"),
            lambda r: _mutate_text(r / "AgentStudy/Services/CurriculumRepository.swift", lambda s: "import SwiftUI\n" + s + "\nlet _leak = PathMapScreenView.self\n"),
        ),
        AdversarialMutant(
            "M26", "Inject hardcoded .padding(.bottom, 34) into MicroLessonRunnerView.swift", "all",
            ("T2-F04-03", "T4-04"),
            lambda r: _mutate_text(r / "AgentStudy/Features/MicroLesson/MicroLessonRunnerView.swift", lambda s: s.replace(".adaptiveBottomActionBar", ".padding(.bottom, 34)\n.adaptiveBottomActionBar")),
        ),
        AdversarialMutant(
            "M27", "Inject fixed Font.system(size: 24) into VaultCardDetailView.swift", "all",
            ("T2-F12-03", "T2-F15-08", "T4-08"),
            lambda r: _mutate_text(r / "AgentStudy/Features/CraftDeck/VaultCardDetailView.swift", lambda s: s.replace('Button("收藏")', 'Text("标题").font(Font.system(size: 24, weight: .bold))\nButton("收藏")')),
        ),
        AdversarialMutant(
            "M28", "Strip accessibilityReduceMotion from PathMapScreenView.swift", "all",
            ("T2-F10-03", "T4-08"),
            lambda r: _mutate_text(r / "AgentStudy/Features/PathMap/PathMapScreenView.swift", lambda s: s.replace("@Environment(\\.accessibilityReduceMotion) private var reduceMotion", "").replace("reduceMotion: reduceMotion", "reduceMotion: false")),
        ),
        AdversarialMutant(
            "M29", "Drop stray AgentStudy/__pycache__/leak.pyc into workspace", "all",
            ("T2-F16-01", "T4-12"),
            lambda r: _create_file(r / "AgentStudy/__pycache__/leak.pyc", b"\x00\x01"),
        ),
        AdversarialMutant(
            "M30", "Delete Plan B design/style-arc-raycast.html", "all",
            ("T1-F16-03", "T2-F16-03", "T3-23", "T4-12"),
            lambda r: _delete_file(r / "design/style-arc-raycast.html"),
        ),
        AdversarialMutant(
            "M31", "Bloat flashcards.json beyond 20_480 bytes", "all",
            ("T1-F06-06", "T2-F06-04"),
            lambda r: _mutate_json(r / "AgentStudy/Resources/Curriculum/flashcards.json", _m31_bloat_flashcards),
        ),
        AdversarialMutant(
            "M32", "Inject out-of-bounds quickCheck.correctIndex=99 & unknown tag in agent-harness.json", "all",
            ("T2-F07-02", "T2-F07-03"),
            lambda r: _mutate_json(r / "AgentStudy/Resources/Curriculum/agent-harness.json", _m32_oob_and_tag),
        ),
        AdversarialMutant(
            "M33", "Introduce World 08 title drift '极简与推理外骨骼岛' in pi-deepseek-harness.json", "all",
            ("T1-F08-03", "T2-F08-03", "T3-02"),
            lambda r: _mutate_json(r / "AgentStudy/Resources/Curriculum/pi-deepseek-harness.json", _m33_world08_drift),
        ),
        AdversarialMutant(
            "M34", "Inject deprecated .foregroundColor(.red) in VaultCardRowView.swift", "2",
            ("T2-F05-04",),
            lambda r: _mutate_text(r / "AgentStudy/Features/CraftDeck/VaultCardRowView.swift", lambda s: s.replace("Text(entry.card.title)", "Text(entry.card.title).foregroundColor(.red)")),
        ),
        AdversarialMutant(
            "M35", "Inject String(format:) INSIDE string interpolation \\(...) in CurriculumRepository.swift", "all",
            ("T2-F03-01", "T2-F15-10", "T4-10"),
            lambda r: _mutate_text(r / "AgentStudy/Services/CurriculumRepository.swift", lambda s: s.replace('return []', 'let _ = "W\\(String(format: "%02d", 1))"\nreturn []')),
        ),
        AdversarialMutant(
            "M36", "Inject unguarded Tier-2 .glassEffect INSIDE Tier-1 #available(iOS 18.0, *) branch", "2",
            ("T2-F04-01",),
            lambda r: _mutate_text(r / "AgentStudy/DesignSystem/AvailabilityChromeModifiers.swift", lambda s: s.replace("self.toolbarVisibility(.hidden, for: .navigationBar)", "self.toolbarVisibility(.hidden, for: .navigationBar).glassEffect(.regular)")),
        ),
        AdversarialMutant(
            "M37", "Inject unguarded Tier-2 ConcentricRectangle() inside guard #available(iOS 26.0, *) else { ... }", "2",
            ("T2-F04-01",),
            lambda r: _mutate_text(r / "AgentStudy/DesignSystem/AvailabilityChromeModifiers.swift", lambda s: s + "\nfunc badGuard() { guard #available(iOS 26.0, *) else { let _ = ConcentricRectangle(); return } }\n"),
        ),
        AdversarialMutant(
            "M38", "Revert PrimaryTab.reviewClinic to '急诊' & inject '闪卡急诊室' in AppRoute.swift", "all",
            ("T1-F01-06", "T2-F15-09", "T4-09"),
            lambda r: _mutate_text(
                r / "AgentStudy/Models/AppRoute.swift",
                lambda s: s.replace('case .reviewClinic: "复盘"', 'case .reviewClinic: "急诊"').replace("闪卡复盘台", "闪卡急诊室"),
            ),
        ),
        AdversarialMutant(
            "M39", "Inject banned medical term '30 秒故障急诊' into career-interview-arena.json", "all",
            ("T2-F08-05", "T2-F15-09", "T4-09"),
            lambda r: _mutate_json(r / "AgentStudy/Resources/Curriculum/career-interview-arena.json", _m39_medical_copy_json),
        ),
        AdversarialMutant(
            "M40", "Revert StudyActivityWorkflow.emergencyClinic30s compactTag to '急诊' in StudySessionAttributes.swift", "all",
            ("T1-F01-06", "T2-F15-09", "T4-09"),
            lambda r: _mutate_text(
                r / "AgentStudy/Models/StudySessionAttributes.swift",
                lambda s: s.replace('case .emergencyClinic30s: "复盘"', 'case .emergencyClinic30s: "急诊"'),
            ),
        ),
        AdversarialMutant(
            "M41", "Drift options.deploymentTarget.iOS from '17.0' to '18.0' in project.yml", "all",
            ("T1-F15-02", "T3-04", "T4-04"),
            lambda r: _mutate_text(r / "project.yml", lambda s: s.replace('    iOS: "17.0"', '    iOS: "18.0"', 1)),
        ),
        AdversarialMutant(
            "M42", "Inject @Environment(\\.accessibilityReduceMotion) directly on TactilePressButtonStyle", "all",
            ("T2-F15-11", "T4-08"),
            lambda r: _mutate_text(
                r / "AgentStudy/DesignSystem/TactilePressButtonStyle.swift",
                lambda s: s.replace(
                    "private let pressedScale: CGFloat",
                    "@Environment(\\.accessibilityReduceMotion) private var directReduceMotion\n    private let pressedScale: CGFloat",
                ),
            ),
        ),
        AdversarialMutant(
            "M43", "Inject main-app-only type AppStateStore reference into AgentStudyWidget/DailyFlashcardWidget.swift", "all",
            ("T2-F15-12", "T4-10"),
            lambda r: _mutate_text(
                r / "AgentStudyWidget/DailyFlashcardWidget.swift",
                lambda s: s + "\nlet _appLeak = AppStateStore.self\n",
            ),
        ),
        AdversarialMutant(
            "M44", "Inject unguarded iOS 18+ .count(where:) into CraftVaultStore.swift", "all",
            ("T2-F04-02", "T2-F15-13", "T4-04"),
            lambda r: _mutate_text(
                r / "AgentStudy/Features/CraftDeck/CraftVaultStore.swift",
                lambda s: s.replace(
                    "entries.filter {",
                    "let _ = entries.count(where: { $0.card.number > 0 })\n        return entries.filter {",
                ),
            ),
        ),
        AdversarialMutant(
            "M45", "Revert SemanticStatusBadgeView.swift to tint text without opaque surfaceCard backdrop", "all",
            ("T2-F04-06", "T4-08"),
            lambda r: _mutate_text(
                r / "AgentStudy/DesignSystem/SemanticStatusBadgeView.swift",
                lambda s: s.replace("SharedDesignTokens.inkPrimary", "tint").replace("shape.fill(SharedDesignTokens.surfaceCard)", ""),
            ),
        ),
        AdversarialMutant(
            "M46", "Re-introduce retired case chapterPreview(ChapterIndexEntry) in AppRoute.swift", "all",
            ("T2-F13-01", "T2-F13-07", "T4-12"),
            lambda r: _mutate_text(
                r / "AgentStudy/Models/AppRoute.swift",
                lambda s: s.replace("case customizationStudio", "case chapterPreview(ChapterIndexEntry)\n    case customizationStudio"),
            ),
        ),
        AdversarialMutant(
            "M47", "Strip .id(activeTab) from NavigationStack in RegularSplitShellView.swift", "all",
            ("T2-F13-08", "T4-04"),
            lambda r: _mutate_text(
                r / "AgentStudy/App/RegularSplitShellView.swift",
                lambda s: s.replace(".id(activeTab)", ""),
            ),
        ),
        AdversarialMutant(
            "M48", "Strip activeLoadTask & vaultCards.isEmpty cold-start guards from AppStateStore.swift", "all",
            ("T2-F13-08", "T4-01"),
            lambda r: _mutate_text(
                r / "AgentStudy/Models/AppStateStore.swift",
                lambda s: s.replace("activeLoadTask", "removedTask").replace("if vaultCards.isEmpty {", "if true {"),
            ),
        ),
        AdversarialMutant(
            "M49", "Revert RaycastSquircleIconView.swift to hardcoded Color.white foreground over Dark Mode accents", "all",
            ("T2-F04-06", "T4-08"),
            lambda r: _mutate_text(
                r / "AgentStudy/DesignSystem/RaycastSquircleIconView.swift",
                lambda s: s.replace(
                    "colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white",
                    "Color.white",
                ),
            ),
        ),
        AdversarialMutant(
            "M50", "Remove explicit init(configuration:) from nested private PressedButtonBody in TactilePressButtonStyle.swift", "all",
            ("T2-F15-03", "T4-10"),
            lambda r: _mutate_text(
                r / "AgentStudy/DesignSystem/TactilePressButtonStyle.swift",
                lambda s: s.replace(
                    "init(configuration: Configuration, pressedScale: CGFloat) {\n                    self.configuration = configuration\n                    self.pressedScale = pressedScale\n                }",
                    "",
                ),
            ),
        ),
    )
