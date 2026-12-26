from __future__ import annotations

import re

from models import SuiteCollector
from p1_p2_models import BANNED_MEDICAL_COPY_RE, REQUIRED_COLORSETS, WORLD_SPECS
from p1_p2_swift_lexer import SwiftFileEntry, get_swift_entries


def _entry_code(entries: dict[str, SwiftFileEntry], rel: str) -> tuple[str | None, str]:
    e = entries.get(rel)
    if e is None:
        return None, f"Missing file: {rel}"
    if e.lex is None:
        return None, e.read_error or f"Unreadable file: {rel}"
    return e.lex.code, ""


def _entry_src(entries: dict[str, SwiftFileEntry], rel: str) -> tuple[str | None, str]:
    e = entries.get(rel)
    if e is None:
        return None, f"Missing file: {rel}"
    if e.src is None:
        return None, e.read_error or f"Unreadable file: {rel}"
    return e.src, ""


def run_tier1_core(collector: SuiteCollector) -> None:
    entries = get_swift_entries(collector)

    # ---------------- F01: Canonical Lesson, Vault & Progress Swift Models (5 checks) ----------------
    def t1_f01_01() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Models/MicroLessonModels.swift")
        if code is None:
            return False, err
        src, _ = _entry_src(entries, "AgentStudy/Models/MicroLessonModels.swift")
        assert src is not None
        required = (
            "WorldCurriculumDocument",
            "MicroLesson",
            "EvolutionTip",
            "ChallengeArchetype",
        )
        missing = [r for r in required if not re.search(rf"\b{r}\b", code)]
        if not re.search(r"\bFSRSSeed(?:Card)?\b", code):
            missing.append("FSRSSeed/FSRSSeedCard")
        if not re.search(r"\bVaultCard(?:Payload|Content|Model|CatalogEntry)?\b", code):
            missing.append("VaultCard*")
        archetypes = ("packet_assembly", "toxic_line_hunt", "protocol_routing_stepper", "guard_switch_replay", "clinic_triage")
        missing_arch = [a for a in archetypes if a not in src]
        if missing or missing_arch:
            return False, f"Missing types={missing}, archetypes={missing_arch}"
        return True, "MicroLessonModels defines canonical document, lesson, vault, evolution, FSRS, and 5 archetypes"

    def t1_f01_02() -> tuple[bool, str]:
        targets = (
            "AgentStudy/Models/MicroLessonModels.swift",
            "AgentStudy/Models/StudyProgressSnapshot.swift",
        )
        issues: list[str] = []
        for rel in targets:
            code, err = _entry_code(entries, rel)
            if code is None:
                issues.append(err)
                continue
            for m in re.finditer(r"\b(?:struct|enum)\s+([A-Z]\w*)(?:\s*<[^>]*>)?\s*:\s*([^{]+)\{", code):
                name, conf = m.group(1), m.group(2)
                if name.endswith("CodingKeys"):
                    continue
                for proto in ("Codable", "Hashable", "Sendable"):
                    if not re.search(rf"\b{proto}\b", conf):
                        issues.append(f"{rel}:{name} missing {proto}")
        return (len(issues) == 0, "; ".join(issues[:6]) if issues else "All canonical models conform to Codable, Hashable, Sendable")

    def t1_f01_03() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Models/StudyProgressSnapshot.swift")
        if code is None:
            return False, err
        req = (
            "StudyProgressSnapshot",
            "completedChapterIDs",
            "unlockedCardNumbers",
            "favoriteCardNumbers",
            "masteredCardNumbers",
            "streakDays",
            "freezeShields",
            "lastStudyDayKey",
            "ProgressPersistenceServing",
            "loadProgress",
            "saveProgress",
        )
        missing = [r for r in req if r not in code]
        if not re.search(r"protocol\s+ProgressPersistenceServing\s*:[^{]*\bSendable\b", code):
            missing.append("ProgressPersistenceServing: Sendable")
        return (not missing, f"Missing in StudyProgressSnapshot.swift: {missing}" if missing else "StudyProgressSnapshot and ProgressPersistenceServing verified")

    def t1_f01_04() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Models/AppRoute.swift")
        if code is None:
            return False, err
        checks = (
            (r"\benum\s+AppDestination\b", "AppDestination enum"),
            (r"case\s+worldOverview\s*\(\s*PillarID\s*\)", ".worldOverview(PillarID)"),
            (r"case\s+microLesson\s*\(\s*ChapterIndexEntry\s*\)", ".microLesson(ChapterIndexEntry)"),
            (r"case\s+vaultCardDetail\s*\(\s*Int\s*\)", ".vaultCardDetail(Int)"),
            (r"case\s+customizationStudio\b", ".customizationStudio"),
        )
        missing = [lbl for pat, lbl in checks if not re.search(pat, code)]
        return (not missing, f"AppRoute.swift missing: {missing}" if missing else "AppDestination covers all canonical P1-P2 routes")

    def t1_f01_05() -> tuple[bool, str]:
        src, err = _entry_src(entries, "AgentStudy/Models/PillarID.swift")
        code, _ = _entry_code(entries, "AgentStudy/Models/PillarID.swift")
        if src is None or code is None:
            return False, err
        missing = [w.pillar for w in WORLD_SPECS if f'"{w.pillar}"' not in src]
        if '"极简与推理外骨骼"' not in src:
            missing.append('World 08 shortTitle "极简与推理外骨骼"')
        if "String(format:" in code:
            missing.append("Contains banned String(format:)")
        return (not missing, f"PillarID.swift issues: {missing}" if missing else "PillarID defines all 9 canonical rawValues and World 08 title cleanly")

    def t1_f01_06() -> tuple[bool, str]:
        route_e = entries.get("AgentStudy/Models/AppRoute.swift")
        attr_e = entries.get("AgentStudy/Models/StudySessionAttributes.swift")
        if route_e is None or route_e.src is None or route_e.lex is None:
            return False, (route_e.read_error if route_e else "Missing file: AgentStudy/Models/AppRoute.swift") or "Unreadable AppRoute.swift"
        if attr_e is None or attr_e.src is None or attr_e.lex is None:
            return False, (attr_e.read_error if attr_e else "Missing file: AgentStudy/Models/StudySessionAttributes.swift") or "Unreadable StudySessionAttributes.swift"
        route_src, attr_src = route_e.src, attr_e.src
        errs: list[str] = []
        for tab_title in ("星图", "手账", "沙盒", "复盘"):
            if f'"{tab_title}"' not in route_src:
                errs.append(f'AppRoute.swift missing bottom tab title "{tab_title}"')
        if "reviewClinic" in route_src and not re.search(
            r'case\s+\.reviewClinic\s*:\s*(?:return\s+)?"复盘"', route_src
        ):
            errs.append('PrimaryTab.reviewClinic title must be "复盘"')
        if "闪卡复盘台" not in route_src:
            errs.append('AppRoute.swift accessibilityLabel must mention "闪卡复盘台"')
        if any(BANNED_MEDICAL_COPY_RE.search(s.text) for s in route_e.lex.strings):
            errs.append("AppRoute.swift contains banned medical term (急诊/急诊室/急症室)")
        if "emergencyClinic30s" in attr_src:
            if not re.search(r'case\s+\.emergencyClinic30s\s*:\s*(?:return\s+)?"复盘"', attr_src):
                errs.append('StudyActivityWorkflow.emergencyClinic30s compactTag must be "复盘"')
        elif "compactTag" not in attr_src or '"复盘"' not in attr_src:
            errs.append('StudySessionAttributes.swift missing compactTag "复盘"')
        if any(BANNED_MEDICAL_COPY_RE.search(s.text) for s in attr_e.lex.strings):
            errs.append("StudySessionAttributes.swift contains banned medical term (急诊/急诊室/急症室)")
        return (not errs, "; ".join(errs[:5]) if errs else 'PrimaryTab ("星图/手账/沙盒/复盘", "闪卡复盘台") & StudyActivityWorkflow compactTag="复盘" verified')

    collector.check("T1-F01-01", 1, "F01", "MicroLessonModels defines canonical lesson/vault/evolution/FSRS/5 archetypes", t1_f01_01)
    collector.check("T1-F01-02", 1, "F01", "Canonical models conform to Codable, Hashable, Sendable", t1_f01_02)
    collector.check("T1-F01-03", 1, "F01", "StudyProgressSnapshot & ProgressPersistenceServing contract", t1_f01_03)
    collector.check("T1-F01-04", 1, "F01", "AppRoute defines P1-P2 AppDestination cases", t1_f01_04)
    collector.check("T1-F01-05", 1, "F01", "PillarID defines 9 canonical pillars, World 08 title, zero String(format:)", t1_f01_05)
    collector.check("T1-F01-06", 1, "F01", "PrimaryTab (星图/手账/沙盒/复盘 + 闪卡复盘台) & Live Activity compactTag == 复盘", t1_f01_06)

    # ---------------- F02: Offline Progress Persistence & App Group Sync (5 checks) ----------------
    def t1_f02_01() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Services/ProgressPersistenceService.swift")
        if code is None:
            return False, err
        ok_actor = bool(re.search(r"\bactor\s+ProgressPersistenceService\b[^{]*ProgressPersistenceServing\b", code))
        ok_init = bool(re.search(r"\binit\s*\([^)]*(?:URL|directory|fileURL|storage)", code, re.I))
        if not ok_actor or not ok_init:
            return False, f"actor={ok_actor}, injectable_init={ok_init}"
        return True, "ProgressPersistenceService is actor conforming to ProgressPersistenceServing with injectable URL"

    def t1_f02_02() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Services/ProgressPersistenceService.swift")
        if code is None:
            return False, err
        has_atomic = ".atomic" in code or "replaceItemAt" in code
        has_json = "JSONEncoder" in code and "JSONDecoder" in code
        return (has_atomic and has_json, f"atomic={has_atomic}, json_codec={has_json}")

    def t1_f02_03() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Models/AppStateStore.swift")
        if code is None:
            return False, err
        req = (
            "progressService",
            "snapshotBridge",
            "completedChapterIDs",
            "unlockedCardNumbers",
            "favoriteCardNumbers",
            "masteredCardNumbers",
            "completeLesson",
            "toggleFavorite",
            "toggleMastery",
        )
        missing = [r for r in req if r not in code]
        has_default_init = False
        for m in re.finditer(r"\binit\s*\(", code):
            from p1_p2_swift_rules import extract_paren_args
            args, _ = extract_paren_args(code, m.end() - 1)
            if "=" in args:
                has_default_init = True
                break
        if not has_default_init:
            missing.append("default-argument init")
        return (not missing, f"AppStateStore missing: {missing}" if missing else "AppStateStore wires persistence, snapshot bridge, and async mutations")

    def t1_f02_04() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Services/AppGroupSnapshotBridge.swift")
        if code is None:
            return False, err
        ok = (
            "WidgetStudySnapshot" in code
            and "SharedWidgetSnapshotStore" in code
            and "Date.now" in code
            and "WidgetCenter" in code
        )
        return ok, "AppGroupSnapshotBridge builds WidgetStudySnapshot with Date.now and reloads WidgetCenter" if ok else "Missing snapshot bridge wiring"

    def t1_f02_05() -> tuple[bool, str]:
        m_code, merr = _entry_code(entries, "AgentStudy/Models/WidgetSnapshotModels.swift")
        i_code, ierr = _entry_code(entries, "AgentStudy/Models/WidgetAppIntents.swift")
        if m_code is None or i_code is None:
            return False, merr or ierr
        has_total = "totalFlashcards" in m_code
        dynamic_cycle = ("totalFlashcards" in i_code or "max(1" in i_code) and "% 12" not in i_code
        return (has_total and dynamic_cycle, f"totalFlashcards={has_total}, dynamic_cycle={dynamic_cycle}")

    collector.check("T1-F02-01", 1, "F02", "ProgressPersistenceService actor with injectable test storage URL", t1_f02_01)
    collector.check("T1-F02-02", 1, "F02", "Atomic UTF-8 JSON persistence (.atomic + JSONEncoder/JSONDecoder)", t1_f02_02)
    collector.check("T1-F02-03", 1, "F02", "AppStateStore wires progressService, snapshotBridge & async mutations", t1_f02_03)
    collector.check("T1-F02-04", 1, "F02", "AppGroupSnapshotBridge publishes WidgetStudySnapshot with Date.now", t1_f02_04)
    collector.check("T1-F02-05", 1, "F02", "WidgetSnapshotModels totalFlashcards & dynamic WidgetAppIntents cycling", t1_f02_05)

    # ---------------- F03: Full-Curriculum Repository & Off-Main-Thread Indexing (5 checks) ----------------
    def t1_f03_01() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Models/CurriculumModels.swift")
        if code is None:
            return False, err
        req = ("protocol CurriculumDataServing", "loadManifest", "loadFlashcards", "loadWorld", "loadLesson", "loadAllVaultCards", "search")
        missing = [r for r in req if r not in code]
        return (not missing, f"CurriculumDataServing missing: {missing}" if missing else "CurriculumDataServing declares all 6 required async methods")

    def t1_f03_02() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Services/CurriculumRepository.swift")
        if code is None:
            return False, err
        ok_actor = bool(re.search(r"\bactor\s+CurriculumRepository\b", code))
        has_cache = bool(re.search(r"\[\s*PillarID\s*:\s*WorldCurriculumDocument\s*\]|cachedWorlds|worldCache", code))
        has_load_world = "func loadWorld" in code
        return (ok_actor and has_cache and has_load_world, f"actor={ok_actor}, world_cache={has_cache}, loadWorld={has_load_world}")

    def t1_f03_03() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Services/CurriculumRepository.swift")
        if code is None:
            return False, err
        ok = "func loadLesson" in code and "func loadAllVaultCards" in code
        return ok, "CurriculumRepository implements loadLesson and loadAllVaultCards" if ok else "Missing loadLesson or loadAllVaultCards"

    def t1_f03_04() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Services/CurriculumRepository.swift")
        if code is None:
            return False, err
        has_lsc = "localizedStandardContains" in code
        has_search = "func search" in code
        return (has_lsc and has_search, f"func_search={has_search}, localizedStandardContains={has_lsc}")

    def t1_f03_05() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Models/CurriculumModels.swift")
        if code is None:
            return False, err
        has_struct = "CommandSearchResult" in code
        has_kinds = all(k in code for k in ("world", "chapter", "flashcard")) and ("vaultCard" in code or "card" in code.lower())
        return (has_struct and has_kinds, f"CommandSearchResult={has_struct}, kinds={has_kinds}")

    collector.check("T1-F03-01", 1, "F03", "CurriculumDataServing protocol declares all 6 async methods", t1_f03_01)
    collector.check("T1-F03-02", 1, "F03", "CurriculumRepository actor with lazy cached 9-world loader", t1_f03_02)
    collector.check("T1-F03-03", 1, "F03", "CurriculumRepository implements loadLesson and loadAllVaultCards", t1_f03_03)
    collector.check("T1-F03-04", 1, "F03", "CurriculumRepository search uses localizedStandardContains", t1_f03_04)
    collector.check("T1-F03-05", 1, "F03", "CommandSearchResult supports worlds, lessons, vault cards & flashcards", t1_f03_05)

    # ---------------- F04: Progressive Dual-Device Chrome & Triple-Channel Badges (5 checks) ----------------
    def t1_f04_01() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/DesignSystem/AvailabilityChromeModifiers.swift")
        if code is None:
            return False, err
        req = ("adaptiveNavigationBarHidden", "adaptiveBottomActionBar", "adaptiveFloatingChrome")
        missing = [r for r in req if r not in code]
        return (not missing, f"AvailabilityChromeModifiers missing: {missing}" if missing else "All 3 adaptive chrome modifiers defined")

    def t1_f04_02() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/DesignSystem/AvailabilityChromeModifiers.swift")
        if code is None:
            return False, err
        ok = (
            bool(re.search(r"#available\s*\(\s*iOS\s+18", code))
            and ".toolbarVisibility(.hidden, for: .navigationBar)" in code
            and ".toolbar(.hidden, for: .navigationBar)" in code
        )
        return ok, "Tier-1 #available(iOS 18) toolbarVisibility paired with iOS 17 fallback" if ok else "Missing paired iOS 18/17 navigation bar hiding"

    def t1_f04_03() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/DesignSystem/AvailabilityChromeModifiers.swift")
        if code is None:
            return False, err
        has_26 = bool(re.search(r"#available\s*\(\s*iOS\s+26", code))
        has_modern = ".glassEffect(" in code and ".safeAreaBar(" in code
        has_fallback = ".safeAreaInset(" in code and ("surfaceCard" in code or "borderHairline" in code)
        return (has_26 and has_modern and has_fallback, f"ios26={has_26}, modern={has_modern}, fallback={has_fallback}")

    def t1_f04_04() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/DesignSystem/SemanticStatusBadgeView.swift")
        if code is None:
            return False, err
        has_struct = "SemanticStatusBadgeView" in code
        has_icon = "Image(systemName:" in code or "Label(" in code
        has_text = "Text(" in code or "Label(" in code
        has_tokens = all(t in code for t in ("statusVerified", "statusWarning", "statusFault"))
        has_a11y = "accessibilityDifferentiateWithoutColor" in code or "accessibilityLabel" in code or "accessibilityElement" in code
        ok = has_struct and has_icon and has_text and has_tokens and has_a11y
        return ok, f"struct={has_struct}, icon={has_icon}, text={has_text}, tokens={has_tokens}, a11y={has_a11y}"

    def t1_f04_05() -> tuple[bool, str]:
        xc = collector.root / "AgentStudy" / "Resources" / "Assets.xcassets"
        missing = [c for c in REQUIRED_COLORSETS if not (xc / f"{c}.colorset" / "Contents.json").is_file()]
        return (not missing, f"Missing colorsets: {missing[:6]}" if missing else f"All {len(REQUIRED_COLORSETS)} Display P3 colorsets present")

    collector.check("T1-F04-01", 1, "F04", "AvailabilityChromeModifiers exposes all 3 adaptive modifiers", t1_f04_01)
    collector.check("T1-F04-02", 1, "F04", "Tier-1 #available(iOS 18) toolbarVisibility + iOS 17 fallback", t1_f04_02)
    collector.check("T1-F04-03", 1, "F04", "Tier-2 #available(iOS 26) glassEffect/safeAreaBar + iOS 17 Craft fallback", t1_f04_03)
    collector.check("T1-F04-04", 1, "F04", "SemanticStatusBadgeView triple-channel status + accessibility", t1_f04_04)
    collector.check("T1-F04-05", 1, "F04", "All 38 Display P3 colorsets present in Assets.xcassets", t1_f04_05)

    # ---------------- F05: P0 Hygiene & State-Guard Hardening (5 checks) ----------------
    def t1_f05_01() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Models/AppStateStore.swift")
        if code is None:
            return False, err
        ok = bool(re.search(r"subscript\s*\(\s*pathFor\s+\w+\s*:\s*PrimaryTab\s*\)\s*->\s*\[\s*AppDestination\s*\]", code))
        return ok, "AppStateStore defines subscript(pathFor:) -> [AppDestination]" if ok else "Missing subscript(pathFor:) in AppStateStore.swift"

    def t1_f05_02() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Models/AppStateStore.swift")
        if code is None:
            return False, err
        guards = len(re.findall(r"guard\s+[^;\n]*!=", code))
        has_fns = all(fn in code for fn in ("func selectTab", "func selectPillar", "func setPath", "func push"))
        return (has_fns and guards >= 3, f"methods={has_fns}, equality_guards={guards}")

    def t1_f05_03() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Models/AppStateStore.swift")
        if code is None:
            return False, err
        ok_streak = bool(re.search(r"\bstreakDays\s*:\s*Int\s*=\s*0\b", code))
        no_fake = not bool(re.search(r"\bstreakDays\s*:\s*Int\s*=\s*12\b", code))
        return (ok_streak and no_fake, f"streakDays_zero={ok_streak}, no_fake_12={no_fake}")

    def t1_f05_04() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Models/WidgetSnapshotModels.swift")
        if code is None:
            return False, err
        has_now = "Date.now" in code or bool(re.search(r"\bDate\s*=\s*\.now\b", code))
        no_legacy_date = not bool(re.search(r"\bDate\s*\(\s*\)", code))
        truthful = (
            bool(re.search(r"completedChapters\s*(?::\s*Int\s*=|:)\s*0\b", code))
            and bool(re.search(r"streakDays\s*(?::\s*Int\s*=|:)\s*0\b", code))
        )
        return (
            has_now and no_legacy_date and truthful,
            f"Date.now={has_now}, no_Date()={no_legacy_date}, truthful_fallback={truthful}",
        )

    def t1_f05_05() -> tuple[bool, str]:
        code, err = _entry_code(entries, "AgentStudy/Models/AppStateStore.swift")
        if code is None:
            return False, err
        has_set = bool(re.search(r"completedChapterIDs\s*:\s*Set<String>", code))
        has_insert = "completedChapterIDs.insert(" in code or "unlockedCardNumbers.insert(" in code
        return (has_set and has_insert, f"set_backed={has_set}, idempotent_insert={has_insert}")

    collector.check("T1-F05-01", 1, "F05", "AppStateStore defines subscript(pathFor:) replacing Binding(get:set:)", t1_f05_01)
    collector.check("T1-F05-02", 1, "F05", "AppStateStore guards selectTab/selectPillar/setPath/push mutations", t1_f05_02)
    collector.check("T1-F05-03", 1, "F05", "AppStateStore uses truthful first-run defaults (streakDays = 0)", t1_f05_03)
    collector.check("T1-F05-04", 1, "F05", "WidgetSnapshotModels uses Date.now and truthful zero fallback", t1_f05_04)
    collector.check("T1-F05-05", 1, "F05", "AppStateStore completeLesson uses Set-backed idempotency", t1_f05_05)
