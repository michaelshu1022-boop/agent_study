from __future__ import annotations

from models import SuiteCollector
from p1_p2_json_analyzer import analyze_curriculum
from p1_p2_models import (
    ACT_EVOLUTION_CODES,
    ACT_WORLDS,
    CANONICAL_ARCHETYPES,
    EXPECTED_CURRICULUM_JSONS,
    FLASHCARDS_MAX_BYTES,
    REQUIRED_EVOLUTION_CODES,
)


def _act_check_exists(audit, act: int) -> tuple[bool, str]:
    specs = ACT_WORLDS[act]
    errs: list[str] = []
    total = 0
    for s in specs:
        wa = audit.worlds.get(s.pillar)
        if wa is None or not wa.exists or wa.parse_error:
            errs.append(f"{s.filename}: {wa.parse_error if wa else 'missing'}")
            continue
        if wa.lesson_count != 7:
            errs.append(f"{s.filename}: {wa.lesson_count} lessons != 7")
        total += wa.lesson_count
    return (not errs and total == 21, "; ".join(errs) if errs else f"Act {act}: 3 worlds, {total} lessons valid UTF-8 JSON")


def _act_check_schema(audit, act: int) -> tuple[bool, str]:
    errs: list[str] = []
    for s in ACT_WORLDS[act]:
        wa = audit.worlds.get(s.pillar)
        if wa is None or wa.parse_error:
            errs.append(f"{s.filename} unavailable")
        else:
            errs.extend(wa.schema_errors)
            errs.extend(wa.bounds_errors)
    return (not errs, "; ".join(errs[:6]) if errs else f"Act {act}: all 21 lessons satisfy unified World JSON Schema")


def _act_check_cards_parity(audit, act: int) -> tuple[bool, str]:
    specs = ACT_WORLDS[act]
    expected_cards = [n for s in specs for n in range(s.card_start, s.card_end + 1)]
    found_cards: list[int] = []
    errs: list[str] = []
    for s in specs:
        wa = audit.worlds.get(s.pillar)
        if wa is None or wa.data is None:
            errs.append(f"{s.filename} missing")
            continue
        if s.number == 8 and wa.data.get("worldTitle") != "极简与推理外骨骼":
            errs.append(f"World 08 worldTitle={wa.data.get('worldTitle')!r} != '极简与推理外骨骼'")
        for l in wa.data.get("lessons", []):
            if isinstance(l, dict) and isinstance(l.get("vaultCard"), dict):
                num = l["vaultCard"].get("number")
                if isinstance(num, int):
                    found_cards.append(num)
    act_pillars = {s.pillar for s in specs}
    act_files = {s.filename for s in specs}
    act_ids = {f"ch-{s.number:02d}-{i:02d}" for s in specs for i in range(1, 8)}
    for pe in audit.parity_errors:
        if any(pe.startswith(p) for p in act_pillars | act_files | act_ids):
            errs.append(pe)
    if sorted(found_cards) != expected_cards:
        errs.append(f"cards {sorted(found_cards)[:6]}.. != expected {expected_cards[0]}..{expected_cards[-1]}")
    return (not errs, "; ".join(errs[:6]) if errs else f"Act {act}: cards #{expected_cards[0]:02d}-#{expected_cards[-1]:02d} match manifest 1:1")


def _act_check_evo(audit, act: int) -> tuple[bool, str]:
    req = ACT_EVOLUTION_CODES[act]
    found: set[str] = set()
    errs: list[str] = []
    for s in ACT_WORLDS[act]:
        wa = audit.worlds.get(s.pillar)
        if wa is None or wa.parse_error:
            errs.append(f"{s.filename} missing")
        else:
            found.update(wa.evo_codes)
            errs.extend(wa.evo_errors)
    missing = sorted(req - found)
    if missing:
        errs.append(f"Missing required evolutionTip on {missing}")
    return (not errs, "; ".join(errs[:6]) if errs else f"Act {act}: required evolutionTips present ({sorted(req)})")


def run_tier1_curriculum(collector: SuiteCollector) -> None:
    audit = analyze_curriculum(collector)

    # ---------------- F06: Act I Curriculum JSONs & Manifest/Flashcard Cleanup (6 checks) ----------------
    collector.check("T1-F06-01", 1, "F06", "Act I JSONs (mcp/skills/a2a) exist with 21 valid lessons", lambda: _act_check_exists(audit, 1))
    collector.check("T1-F06-02", 1, "F06", "All 21 Act I lessons satisfy unified World JSON Schema", lambda: _act_check_schema(audit, 1))
    collector.check("T1-F06-03", 1, "F06", "Act I vault cards #01-#21 match curriculum-manifest.json 1:1", lambda: _act_check_cards_parity(audit, 1))
    collector.check("T1-F06-04", 1, "F06", "Act I includes required evolutionTip on 1.4, 1.6, 3.2", lambda: _act_check_evo(audit, 1))

    def t1_f06_05() -> tuple[bool, str]:
        if audit.manifest_error or audit.manifest_data is None:
            return False, audit.manifest_error or "Missing manifest"
        errs: list[str] = []
        if audit.manifest_data.get("totalWorlds") != 9 or audit.manifest_data.get("totalChapters") != 63:
            errs.append("totalWorlds != 9 or totalChapters != 63")
        if audit.manifest_broken_kw:
            errs.append(f"Broken keywords: {audit.manifest_broken_kw[:6]}")
        if not audit.manifest_91_has_l1:
            errs.append("Chapter 9.1 keywords missing L1 / L0-L3")
        return (not errs, "; ".join(errs) if errs else "curriculum-manifest.json clean (9 worlds, 63 chapters, 0 broken keywords, 9.1 includes L1)")

    def t1_f06_06() -> tuple[bool, str]:
        if audit.flashcards_error or audit.flashcards_data is None:
            return False, audit.flashcards_error or "Missing flashcards.json"
        errs: list[str] = []
        if audit.flashcards_harness_code != "4.4":
            errs.append(f"fc-harness-loop chapterCode={audit.flashcards_harness_code!r} != '4.4'")
        if len(audit.flashcards_data) < 12:
            errs.append(f"flashcards count={len(audit.flashcards_data)} < 12")
        if audit.flashcards_missing_worlds:
            errs.append(f"flashcards missing worlds: {audit.flashcards_missing_worlds}")
        if audit.flashcards_bytes > FLASHCARDS_MAX_BYTES:
            errs.append(f"flashcards.json {audit.flashcards_bytes}B > {FLASHCARDS_MAX_BYTES}B")
        return (not errs, "; ".join(errs) if errs else f"flashcards.json valid ({len(audit.flashcards_data)} cards, 9 worlds, {audit.flashcards_bytes}B, fc-harness-loop=4.4)")

    collector.check("T1-F06-05", 1, "F06", "curriculum-manifest.json clean keywords & 9-world/63-chapter counts", t1_f06_05)
    collector.check("T1-F06-06", 1, "F06", "flashcards.json fc-harness-loop=4.4, 9-world coverage, <= 20 KB", t1_f06_06)

    # ---------------- F07: Act II Curriculum JSONs (6 checks) ----------------
    collector.check("T1-F07-01", 1, "F07", "Act II JSONs (agent-harness/multi-agent/frontier-topics) exist with 21 lessons", lambda: _act_check_exists(audit, 2))
    collector.check("T1-F07-02", 1, "F07", "All 21 Act II lessons satisfy unified World JSON Schema", lambda: _act_check_schema(audit, 2))
    collector.check("T1-F07-03", 1, "F07", "Act II vault cards #22-#42 match curriculum-manifest.json 1:1", lambda: _act_check_cards_parity(audit, 2))
    collector.check("T1-F07-04", 1, "F07", "Act II includes required evolutionTip on 6.6, 6.7", lambda: _act_check_evo(audit, 2))

    def t1_f07_05() -> tuple[bool, str]:
        errs: list[str] = []
        for s in ACT_WORLDS[2]:
            wa = audit.worlds.get(s.pillar)
            if wa is None or wa.parse_error:
                errs.append(f"{s.filename} missing")
            else:
                errs.extend(wa.tag_arch_errors)
        return (not errs, "; ".join(errs[:6]) if errs else "Act II uses only canonical 9-tag vocabulary and 5 archetypes")

    def t1_f07_06() -> tuple[bool, str]:
        errs: list[str] = []
        for s in ACT_WORLDS[2]:
            wa = audit.worlds.get(s.pillar)
            if wa is None or wa.parse_error:
                errs.append(f"{s.filename} missing")
            else:
                errs.extend(wa.substantive_errors)
                errs.extend(wa.schema_errors[:3])
        return (not errs, "; ".join(errs[:6]) if errs else "Act II lessons contain substantive technical Chinese explanations & wire payloads")

    collector.check("T1-F07-05", 1, "F07", "Act II tags & archetypes conform strictly to canonical vocabularies", t1_f07_05)
    collector.check("T1-F07-06", 1, "F07", "Act II lessons provide substantive non-stub explanations & payloads", t1_f07_06)

    # ---------------- F08: Act III Curriculum JSONs & Complete 11-JSON Corpus (6 checks) ----------------
    collector.check("T1-F08-01", 1, "F08", "Act III JSONs (react-loop/pi-deepseek/career) exist with 21 lessons", lambda: _act_check_exists(audit, 3))
    collector.check("T1-F08-02", 1, "F08", "All 21 Act III lessons satisfy unified World JSON Schema", lambda: _act_check_schema(audit, 3))
    collector.check("T1-F08-03", 1, "F08", "Act III vault cards #43-#63 & World 08 title match manifest 1:1", lambda: _act_check_cards_parity(audit, 3))
    collector.check("T1-F08-04", 1, "F08", "Act III includes required evolutionTip on 7.1, 7.5-7.7, 8.1, 8.3, 8.5, 8.7", lambda: _act_check_evo(audit, 3))

    def t1_f08_05() -> tuple[bool, str]:
        missing = sorted(CANONICAL_ARCHETYPES - set(audit.all_archetype_counts))
        low = {k: v for k, v in audit.all_archetype_counts.items() if v < 3}
        if missing or low:
            return False, f"Missing archetypes={missing}, under-represented={low}, counts={audit.all_archetype_counts}"
        return True, f"All 5 challenge archetypes well-distributed across 63 lessons: {audit.all_archetype_counts}"

    def t1_f08_06() -> tuple[bool, str]:
        curr_dir = collector.root / "AgentStudy" / "Resources" / "Curriculum"
        missing_files = [f for f in EXPECTED_CURRICULUM_JSONS if not (curr_dir / f).is_file()]
        errs: list[str] = []
        if missing_files:
            errs.append(f"Missing JSONs: {missing_files}")
        if len(set(audit.all_lesson_ids)) != 63:
            errs.append(f"unique lesson IDs={len(set(audit.all_lesson_ids))} != 63")
        if sorted(set(audit.all_card_numbers)) != list(range(1, 64)):
            errs.append(f"unique vault cards={len(set(audit.all_card_numbers))} != 63 (#01-#63)")
        if not REQUIRED_EVOLUTION_CODES.issubset(audit.all_evo_codes):
            errs.append(f"missing evo tips={sorted(REQUIRED_EVOLUTION_CODES - audit.all_evo_codes)}")
        return (not errs, "; ".join(errs) if errs else f"All 11/11 JSONs present: 63 lessons, #01-#63 cards, {len(audit.all_evo_codes)} evolutionTips")

    collector.check("T1-F08-05", 1, "F08", "All 5 challenge archetypes exercised across the 63-lesson corpus", t1_f08_05)
    collector.check("T1-F08-06", 1, "F08", "All 11/11 curriculum JSONs complete (63 lessons, #01-#63, >= 13 evoTips)", t1_f08_06)
