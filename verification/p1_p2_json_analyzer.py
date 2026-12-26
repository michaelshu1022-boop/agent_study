from __future__ import annotations

from dataclasses import dataclass, field
import json
import re
from typing import Any

from models import SuiteCollector
from p1_p2_json_lesson_validator import (
    WorldAudit,
    is_nonempty_str,
    scan_json_copy,
    validate_lesson,
)
from p1_p2_models import (
    ALLOWED_TRAILING_SLASH_KEYWORDS,
    BROKEN_MANIFEST_KEYWORDS,
    WORLD_SPECS,
    read_cached_text,
)


@dataclass
class CurriculumAudit:
    manifest_data: dict[str, Any] | None = None
    manifest_error: str | None = None
    manifest_chapters_by_id: dict[str, dict[str, Any]] = field(default_factory=dict)
    manifest_chapters_by_code: dict[str, dict[str, Any]] = field(default_factory=dict)
    manifest_world_titles: dict[str, str] = field(default_factory=dict)
    manifest_broken_kw: list[str] = field(default_factory=list)
    manifest_dup_slash_kw: list[str] = field(default_factory=list)
    manifest_91_has_l1: bool = False
    flashcards_data: list[dict[str, Any]] | None = None
    flashcards_error: str | None = None
    flashcards_bytes: int = 0
    flashcards_harness_code: str | None = None
    flashcards_invalid_refs: list[str] = field(default_factory=list)
    flashcards_dup_ids: list[str] = field(default_factory=list)
    flashcards_missing_worlds: list[str] = field(default_factory=list)
    worlds: dict[str, WorldAudit] = field(default_factory=dict)
    parity_errors: list[str] = field(default_factory=list)
    global_dup_errors: list[str] = field(default_factory=list)
    all_archetype_counts: dict[str, int] = field(default_factory=dict)
    all_evo_codes: set[str] = field(default_factory=set)
    all_card_numbers: list[int] = field(default_factory=list)
    all_lesson_ids: list[str] = field(default_factory=list)
    all_lesson_codes: list[str] = field(default_factory=list)
    manifest_copy_errors: list[str] = field(default_factory=list)
    flashcards_copy_errors: list[str] = field(default_factory=list)


def analyze_curriculum(collector: SuiteCollector) -> CurriculumAudit:
    cached = collector.cache.get("_curriculum_audit")
    if cached is not None:
        return cached

    audit = CurriculumAudit()
    curr_dir = collector.root / "AgentStudy" / "Resources" / "Curriculum"

    # 1. curriculum-manifest.json
    mpath = curr_dir / "curriculum-manifest.json"
    mtext, merr = read_cached_text(collector, mpath)
    if mtext is None:
        audit.manifest_error = merr or "Missing curriculum-manifest.json"
    else:
        try:
            mdata = json.loads(mtext)
            if not isinstance(mdata, dict) or not isinstance(mdata.get("worlds"), list):
                audit.manifest_error = "curriculum-manifest.json root must be object with worlds[]"
            else:
                audit.manifest_data = mdata
                audit.manifest_copy_errors = scan_json_copy("curriculum-manifest.json", mdata)
                for w in mdata["worlds"]:
                    if not isinstance(w, dict):
                        continue
                    wid = w.get("id")
                    if isinstance(wid, str):
                        audit.manifest_world_titles[wid] = str(w.get("title", ""))
                    for ch in w.get("chapters", []):
                        if not isinstance(ch, dict):
                            continue
                        cid = ch.get("id")
                        ccode = ch.get("code")
                        if isinstance(cid, str):
                            audit.manifest_chapters_by_id[cid] = ch
                        if isinstance(ccode, str):
                            audit.manifest_chapters_by_code[ccode] = ch
                        kws = ch.get("keywords", [])
                        if isinstance(kws, list):
                            seen_lower: set[str] = set()
                            for kw in kws:
                                if not isinstance(kw, str):
                                    continue
                                if kw in BROKEN_MANIFEST_KEYWORDS:
                                    audit.manifest_broken_kw.append(f"{ccode}:{kw!r}")
                                if kw.endswith("/") and kw not in ALLOWED_TRAILING_SLASH_KEYWORDS:
                                    audit.manifest_dup_slash_kw.append(f"{ccode}:trailing-slash {kw!r}")
                                kl = kw.lower()
                                if kl in seen_lower:
                                    audit.manifest_dup_slash_kw.append(f"{ccode}:dup {kw!r}")
                                seen_lower.add(kl)
                            if ccode == "9.1":
                                joined = " ".join(str(k) for k in kws)
                                if re.search(r"\bL1\b|L0[–\-~]L3", joined):
                                    audit.manifest_91_has_l1 = True
        except json.JSONDecodeError as exc:
            audit.manifest_error = f"Invalid JSON in curriculum-manifest.json: {exc}"

    # 2. flashcards.json
    fpath = curr_dir / "flashcards.json"
    ftext, ferr = read_cached_text(collector, fpath)
    if ftext is None:
        audit.flashcards_error = ferr or "Missing flashcards.json"
    else:
        audit.flashcards_bytes = len(ftext.encode("utf-8"))
        try:
            fdata = json.loads(ftext)
            if not isinstance(fdata, list):
                audit.flashcards_error = "flashcards.json must be JSON array"
            else:
                audit.flashcards_data = fdata
                audit.flashcards_copy_errors = scan_json_copy("flashcards.json", fdata)
                seen_fids: set[str] = set()
                covered_pillars: set[str] = set()
                for idx, fc in enumerate(fdata):
                    if not isinstance(fc, dict):
                        audit.flashcards_invalid_refs.append(f"flashcards[{idx}] not dict")
                        continue
                    fid = fc.get("id")
                    pil = fc.get("pillar")
                    cc = fc.get("chapterCode")
                    if isinstance(fid, str):
                        if fid in seen_fids:
                            audit.flashcards_dup_ids.append(fid)
                        seen_fids.add(fid)
                        if fid == "fc-harness-loop":
                            audit.flashcards_harness_code = str(cc)
                    if isinstance(pil, str):
                        covered_pillars.add(pil)
                    mch = audit.manifest_chapters_by_code.get(str(cc))
                    if mch is None or mch.get("pillar") != pil:
                        audit.flashcards_invalid_refs.append(f"{fid}:({pil},{cc})")
                for w in WORLD_SPECS:
                    if w.pillar not in covered_pillars:
                        audit.flashcards_missing_worlds.append(w.pillar)
        except json.JSONDecodeError as exc:
            audit.flashcards_error = f"Invalid JSON in flashcards.json: {exc}"

    # 3. All 9 <pillar>.json world files
    seen_lids: set[str] = set()
    seen_codes: set[str] = set()
    seen_slugs: set[str] = set()
    seen_cards: set[int] = set()
    seen_fsrs: set[str] = set()

    for spec in WORLD_SPECS:
        wa = WorldAudit(spec=spec)
        wpath = curr_dir / spec.filename
        wtext, werr = read_cached_text(collector, wpath)
        if wtext is None:
            wa.parse_error = werr or f"Missing {spec.filename}"
            audit.worlds[spec.pillar] = wa
            continue
        wa.exists = True
        wa.raw_text = wtext
        try:
            wdata = json.loads(wtext)
        except json.JSONDecodeError as exc:
            wa.parse_error = f"Invalid JSON in {spec.filename}: {exc}"
            audit.worlds[spec.pillar] = wa
            continue
        if not isinstance(wdata, dict):
            wa.parse_error = f"{spec.filename} root must be JSON object"
            audit.worlds[spec.pillar] = wa
            continue

        wa.data = wdata
        wa.copy_errors.extend(scan_json_copy(spec.filename, wdata))

        if wdata.get("schemaVersion") != 1:
            wa.schema_errors.append(f"{spec.filename}.schemaVersion != 1")
        if wdata.get("pillar") != spec.pillar:
            wa.schema_errors.append(f"{spec.filename}.pillar != {spec.pillar!r}")
        if wdata.get("worldNumber") != spec.number:
            wa.schema_errors.append(f"{spec.filename}.worldNumber != {spec.number}")
        if wdata.get("worldTitle") != spec.title:
            wa.schema_errors.append(f"{spec.filename}.worldTitle={wdata.get('worldTitle')!r} != {spec.title!r}")
        if not is_nonempty_str(wdata.get("worldBadgeTitle")):
            wa.schema_errors.append(f"{spec.filename}.worldBadgeTitle missing/empty")

        m_wtitle = audit.manifest_world_titles.get(spec.pillar)
        if m_wtitle is not None and wdata.get("worldTitle") != m_wtitle:
            audit.parity_errors.append(f"{spec.pillar}: worldTitle {wdata.get('worldTitle')!r} != manifest {m_wtitle!r}")

        lessons = wdata.get("lessons")
        if not isinstance(lessons, list):
            wa.schema_errors.append(f"{spec.filename}.lessons must be array")
        else:
            wa.lesson_count = len(lessons)
            if len(lessons) != 7:
                wa.schema_errors.append(f"{spec.filename}.lessons count={len(lessons)} != 7")
            for idx, lesson in enumerate(lessons):
                validate_lesson(spec, lesson, idx, wa)
                if not isinstance(lesson, dict):
                    continue
                lid = lesson.get("id")
                code = lesson.get("code")
                slug = lesson.get("slug")
                vc = lesson.get("vaultCard") if isinstance(lesson.get("vaultCard"), dict) else {}
                vnum = vc.get("number")
                fsrs = lesson.get("fsrsSeed") if isinstance(lesson.get("fsrsSeed"), dict) else {}
                fcid = fsrs.get("cardId")

                if isinstance(lid, str):
                    if lid in seen_lids:
                        audit.global_dup_errors.append(f"Duplicate lesson id {lid}")
                    seen_lids.add(lid)
                    audit.all_lesson_ids.append(lid)
                if isinstance(code, str):
                    if code in seen_codes:
                        audit.global_dup_errors.append(f"Duplicate lesson code {code}")
                    seen_codes.add(code)
                    audit.all_lesson_codes.append(code)
                if isinstance(slug, str):
                    if slug in seen_slugs:
                        audit.global_dup_errors.append(f"Duplicate lesson slug {slug}")
                    seen_slugs.add(slug)
                if isinstance(vnum, int) and not isinstance(vnum, bool):
                    if vnum in seen_cards:
                        audit.global_dup_errors.append(f"Duplicate vaultCard.number {vnum}")
                    seen_cards.add(vnum)
                    audit.all_card_numbers.append(vnum)
                if isinstance(fcid, str):
                    if fcid in seen_fsrs:
                        audit.global_dup_errors.append(f"Duplicate fsrsSeed.cardId {fcid}")
                    seen_fsrs.add(fcid)

                mch = audit.manifest_chapters_by_id.get(str(lid))
                if mch is None:
                    audit.parity_errors.append(f"{spec.filename}:{lid} not found in manifest")
                else:
                    if mch.get("code") != code:
                        audit.parity_errors.append(f"{lid}: code {code!r} != manifest {mch.get('code')!r}")
                    if mch.get("title") != lesson.get("title"):
                        audit.parity_errors.append(f"{lid}: title {lesson.get('title')!r} != manifest {mch.get('title')!r}")
                    if mch.get("vaultCardNumber") != vnum:
                        audit.parity_errors.append(f"{lid}: card# {vnum!r} != manifest {mch.get('vaultCardNumber')!r}")
                    if mch.get("vaultCardTitle") != vc.get("title"):
                        audit.parity_errors.append(f"{lid}: cardTitle {vc.get('title')!r} != manifest {mch.get('vaultCardTitle')!r}")

        for arch, cnt in wa.archetype_counts.items():
            audit.all_archetype_counts[arch] = audit.all_archetype_counts.get(arch, 0) + cnt
        audit.all_evo_codes.update(wa.evo_codes)
        audit.worlds[spec.pillar] = wa

    collector.cache["_curriculum_audit"] = audit
    return audit
