from __future__ import annotations

from models import SuiteCollector
from p1_p2_json_analyzer import analyze_curriculum
from p1_p2_models import ACT_WORLDS, FLASHCARDS_MAX_BYTES, WORLD08_DRIFT


def _act_errs(audit, act: int, attr: str) -> list[str]:
    errs: list[str] = []
    for s in ACT_WORLDS[act]:
        wa = audit.worlds.get(s.pillar)
        if wa is None or wa.parse_error:
            errs.append(f"{s.filename}: {wa.parse_error if wa else 'missing'}")
        else:
            errs.extend(getattr(wa, attr))
    return errs


def run_tier2_curriculum(collector: SuiteCollector) -> None:
    audit = analyze_curriculum(collector)

    # ---------------- F06: Act I + Manifest + Flashcards Negative Guards (6 checks) ----------------
    def t2_f06_01() -> tuple[bool, str]:
        if audit.manifest_error:
            return False, audit.manifest_error
        return (
            not audit.manifest_broken_kw,
            f"Broken manifest keywords: {audit.manifest_broken_kw[:8]}" if audit.manifest_broken_kw else "Zero broken manifest keywords (vs/true/MB/Pass/Token/etc.)",
        )

    def t2_f06_02() -> tuple[bool, str]:
        if audit.manifest_error:
            return False, audit.manifest_error
        return (
            not audit.manifest_dup_slash_kw,
            f"Manifest duplicate/slash keywords: {audit.manifest_dup_slash_kw[:8]}" if audit.manifest_dup_slash_kw else "Zero case-duplicate or dangling-slash keywords in manifest",
        )

    def t2_f06_03() -> tuple[bool, str]:
        if audit.flashcards_error:
            return False, audit.flashcards_error
        errs = list(audit.flashcards_invalid_refs)
        if audit.flashcards_harness_code == "4.2" or audit.flashcards_harness_code != "4.4":
            errs.append(f"fc-harness-loop chapterCode={audit.flashcards_harness_code!r} (must be '4.4')")
        return (not errs, "; ".join(errs[:6]) if errs else "All flashcard (pillar, chapterCode) refs valid & fc-harness-loop != 4.2")

    def t2_f06_04() -> tuple[bool, str]:
        if audit.flashcards_error:
            return False, audit.flashcards_error
        errs: list[str] = []
        if audit.flashcards_bytes > FLASHCARDS_MAX_BYTES:
            errs.append(f"flashcards.json {audit.flashcards_bytes}B > {FLASHCARDS_MAX_BYTES}B")
        if audit.flashcards_dup_ids:
            errs.append(f"Duplicate flashcard IDs: {audit.flashcards_dup_ids}")
        if audit.flashcards_missing_worlds:
            errs.append(f"Missing worlds in flashcards.json: {audit.flashcards_missing_worlds}")
        return (not errs, "; ".join(errs) if errs else f"flashcards.json <= 20 KB ({audit.flashcards_bytes}B), unique IDs, all 9 worlds")

    def t2_f06_05() -> tuple[bool, str]:
        errs = _act_errs(audit, 1, "bounds_errors") + _act_errs(audit, 1, "tag_arch_errors")
        return (not errs, "; ".join(errs[:6]) if errs else "Act I: zero out-of-bounds indices, orphan IDs, or unknown tags/archetypes")

    def t2_f06_06() -> tuple[bool, str]:
        errs = _act_errs(audit, 1, "copy_errors") + audit.manifest_copy_errors + audit.flashcards_copy_errors
        return (not errs, "; ".join(errs[:6]) if errs else "Act I + manifest + flashcards: zero banned copy, placeholders, or Round 1 drift")

    collector.check("T2-F06-01", 2, "F06", "Zero broken manifest keywords (vs/true/MB/Pass/Token//etc.)", t2_f06_01)
    collector.check("T2-F06-02", 2, "F06", "Zero case-insensitive duplicate or dangling-slash manifest keywords", t2_f06_02)
    collector.check("T2-F06-03", 2, "F06", "flashcards.json zero invalid (pillar, chapterCode) refs & fc-harness-loop != 4.2", t2_f06_03)
    collector.check("T2-F06-04", 2, "F06", "flashcards.json <= 20 KB, zero duplicate IDs, zero missing worlds", t2_f06_04)
    collector.check("T2-F06-05", 2, "F06", "Act I zero out-of-bounds correctIndex, orphan IDs, unknown tags/archetypes", t2_f06_05)
    collector.check("T2-F06-06", 2, "F06", "Act I + manifest + flashcards zero banned copy/placeholders/Round 1 drift", t2_f06_06)

    # ---------------- F07: Act II Negative Guards (6 checks) ----------------
    collector.check("T2-F07-01", 2, "F07", "Act II zero missing required schema fields or wrong types", lambda: (not (e := _act_errs(audit, 2, "schema_errors")), "; ".join(e[:6]) if e else "Act II schema clean"))
    collector.check("T2-F07-02", 2, "F07", "Act II zero out-of-bounds correctIndex, orphan correctItemIDs, or dup item IDs", lambda: (not (e := _act_errs(audit, 2, "bounds_errors")), "; ".join(e[:6]) if e else "Act II bounds clean"))
    collector.check("T2-F07-03", 2, "F07", "Act II zero unknown tags or unknown challenge archetypes", lambda: (not (e := _act_errs(audit, 2, "tag_arch_errors")), "; ".join(e[:6]) if e else "Act II tags & archetypes canonical"))
    collector.check("T2-F07-04", 2, "F07", "Act II zero null/malformed evolutionTip on required 6.6 & 6.7", lambda: (not (e := _act_errs(audit, 2, "evo_errors")), "; ".join(e[:6]) if e else "Act II evolutionTips clean"))
    collector.check("T2-F07-05", 2, "F07", "Act II zero banned Chinese copy, placeholders, or Round 1 drift", lambda: (not (e := _act_errs(audit, 2, "copy_errors")), "; ".join(e[:6]) if e else "Act II copywriting clean"))
    collector.check("T2-F07-06", 2, "F07", "Act II fsrsSeed has valid positive ascending initialIntervalsDays", lambda: (not (e := _act_errs(audit, 2, "fsrs_errors")), "; ".join(e[:6]) if e else "Act II FSRS seeds valid"))

    # ---------------- F08: Act III & Global Corpus Negative Guards (6 checks) ----------------
    collector.check("T2-F08-01", 2, "F08", "Act III zero missing required schema fields or wrong types", lambda: (not (e := _act_errs(audit, 3, "schema_errors")), "; ".join(e[:6]) if e else "Act III schema clean"))
    collector.check("T2-F08-02", 2, "F08", "Act III zero out-of-bounds correctIndex, orphan correctItemIDs, or dup item IDs", lambda: (not (e := _act_errs(audit, 3, "bounds_errors")), "; ".join(e[:6]) if e else "Act III bounds clean"))

    def t2_f08_03() -> tuple[bool, str]:
        errs = _act_errs(audit, 3, "tag_arch_errors")
        w8 = audit.worlds.get("pi-deepseek-harness")
        if w8 is None or w8.data is None:
            errs.append("pi-deepseek-harness.json missing")
        elif w8.data.get("worldTitle") != "极简与推理外骨骼" or WORLD08_DRIFT in w8.raw_text:
            errs.append(f"World 08 title drift: {w8.data.get('worldTitle')!r}")
        return (not errs, "; ".join(errs[:6]) if errs else "Act III tags/archetypes canonical & World 08 strictly '极简与推理外骨骼'")

    collector.check("T2-F08-03", 2, "F08", "Act III zero unknown tags/archetypes & zero World 08 title drift", t2_f08_03)
    collector.check("T2-F08-04", 2, "F08", "Act III zero null/malformed evolutionTip on 7.1, 7.5-7.7, 8.1, 8.3, 8.5, 8.7", lambda: (not (e := _act_errs(audit, 3, "evo_errors")), "; ".join(e[:6]) if e else "Act III evolutionTips clean"))
    collector.check("T2-F08-05", 2, "F08", "Act III zero banned Chinese copy, placeholders, or fake marketing claims", lambda: (not (e := _act_errs(audit, 3, "copy_errors")), "; ".join(e[:6]) if e else "Act III copywriting clean"))

    def t2_f08_06() -> tuple[bool, str]:
        errs = list(audit.global_dup_errors) + _act_errs(audit, 1, "fsrs_errors") + _act_errs(audit, 3, "fsrs_errors")
        if len(audit.all_lesson_ids) != 63:
            errs.append(f"Total lessons across 9 worlds={len(audit.all_lesson_ids)} != 63")
        return (not errs, "; ".join(errs[:6]) if errs else "Global uniqueness clean: 63 unique lesson IDs, codes, slugs, cards #01-#63 & FSRS IDs")

    collector.check("T2-F08-06", 2, "F08", "Global uniqueness across 9 worlds: zero duplicate IDs, codes, slugs, cards, FSRS", t2_f08_06)
