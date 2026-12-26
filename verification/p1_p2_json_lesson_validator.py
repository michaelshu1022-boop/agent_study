from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any

from p1_p2_models import (
    BANNED_CHINESE_COPY,
    BANNED_MEDICAL_COPY_RE,
    BANNED_PLACEHOLDERS_RE,
    CANONICAL_ARCHETYPES,
    CANONICAL_TAGS,
    FAKE_CLAIMS_RE,
    REQUIRED_EVOLUTION_CODES,
    STALE_ROUND1_RE,
    WORLD08_DRIFT,
    WorldSpec,
)


@dataclass
class WorldAudit:
    spec: WorldSpec
    exists: bool = False
    raw_text: str = ""
    data: dict[str, Any] | None = None
    parse_error: str | None = None
    schema_errors: list[str] = field(default_factory=list)
    bounds_errors: list[str] = field(default_factory=list)
    tag_arch_errors: list[str] = field(default_factory=list)
    evo_errors: list[str] = field(default_factory=list)
    fsrs_errors: list[str] = field(default_factory=list)
    copy_errors: list[str] = field(default_factory=list)
    substantive_errors: list[str] = field(default_factory=list)
    evo_codes: set[str] = field(default_factory=set)
    archetype_counts: dict[str, int] = field(default_factory=dict)
    lesson_count: int = 0


def is_nonempty_str(val: Any) -> bool:
    return isinstance(val, str) and len(val.strip()) > 0


def _walk_strings(obj: Any, prefix: str = "") -> list[tuple[str, str]]:
    found: list[tuple[str, str]] = []
    if isinstance(obj, str):
        found.append((prefix, obj))
    elif isinstance(obj, list):
        for idx, item in enumerate(obj):
            found.extend(_walk_strings(item, f"{prefix}[{idx}]"))
    elif isinstance(obj, dict):
        for k, v in obj.items():
            nxt = f"{prefix}.{k}" if prefix else str(k)
            found.extend(_walk_strings(v, nxt))
    return found


def scan_json_copy(label: str, obj: Any) -> list[str]:
    errs: list[str] = []
    for path_k, text in _walk_strings(obj):
        for bad in BANNED_CHINESE_COPY:
            if bad in text:
                errs.append(f"{label}:{path_k} contains banned copy '{bad}'")
        m_med = BANNED_MEDICAL_COPY_RE.search(text)
        if m_med:
            errs.append(
                f"{label}:{path_k} contains banned medical-ambiguity copy {m_med.group(0)!r} (use 复盘台/复盘)"
            )
        if BANNED_PLACEHOLDERS_RE.search(text):
            errs.append(f"{label}:{path_k} contains placeholder marker")
        if STALE_ROUND1_RE.search(text):
            errs.append(f"{label}:{path_k} contains stale Round 1 count")
        if FAKE_CLAIMS_RE.search(text):
            errs.append(f"{label}:{path_k} contains fake marketing claim")
        if WORLD08_DRIFT in text:
            errs.append(f"{label}:{path_k} contains World 08 title drift '{WORLD08_DRIFT}'")
    return errs


def validate_lesson(spec: WorldSpec, lesson: Any, idx: int, wa: WorldAudit) -> None:
    prefix = f"{spec.filename}:lessons[{idx}]"
    if not isinstance(lesson, dict):
        wa.schema_errors.append(f"{prefix} is not an object")
        return

    code = lesson.get("code")
    for req_s in ("id", "pillar", "code", "slug", "title"):
        if not is_nonempty_str(lesson.get(req_s)):
            wa.schema_errors.append(f"{prefix}.{req_s} must be non-empty string")
    if lesson.get("pillar") != spec.pillar:
        wa.schema_errors.append(f"{prefix}.pillar={lesson.get('pillar')!r} != {spec.pillar!r}")

    mins = lesson.get("estimatedMinutes")
    if not isinstance(mins, int) or isinstance(mins, bool) or not (2 <= mins <= 10):
        wa.schema_errors.append(f"{prefix}.estimatedMinutes={mins!r} not int in 2..10")

    tags = lesson.get("tags")
    if not isinstance(tags, list) or not tags or not all(is_nonempty_str(t) for t in tags):
        wa.schema_errors.append(f"{prefix}.tags must be non-empty string list")
    else:
        for t in tags:
            if t not in CANONICAL_TAGS:
                wa.tag_arch_errors.append(f"{prefix}.tags unknown tag {t!r}")

    hb = lesson.get("hookBlock")
    if not isinstance(hb, dict):
        wa.schema_errors.append(f"{prefix}.hookBlock missing/non-dict")
    else:
        for k in ("kickerMono", "sfSymbol", "headline", "body"):
            if not is_nonempty_str(hb.get(k)):
                wa.schema_errors.append(f"{prefix}.hookBlock.{k} missing/empty")

    cb = lesson.get("conceptBlock")
    if not isinstance(cb, dict):
        wa.schema_errors.append(f"{prefix}.conceptBlock missing/non-dict")
    else:
        for k in ("sectionTitle", "plainExplanation", "humanViewLabel", "humanViewSummary", "modelViewLabel", "modelViewMono"):
            if not is_nonempty_str(cb.get(k)):
                wa.schema_errors.append(f"{prefix}.conceptBlock.{k} missing/empty")
        kps = cb.get("keyPoints")
        if not isinstance(kps, list) or len(kps) < 2 or not all(is_nonempty_str(x) for x in kps):
            wa.schema_errors.append(f"{prefix}.conceptBlock.keyPoints must have >= 2 non-empty strings")
        if is_nonempty_str(cb.get("plainExplanation")) and len(cb["plainExplanation"].strip()) < 24:
            wa.substantive_errors.append(f"{prefix}.conceptBlock.plainExplanation too short")

    qc = lesson.get("quickCheck")
    if not isinstance(qc, dict):
        wa.schema_errors.append(f"{prefix}.quickCheck missing/non-dict")
    else:
        for k in ("prompt", "explanation"):
            if not is_nonempty_str(qc.get(k)):
                wa.schema_errors.append(f"{prefix}.quickCheck.{k} missing/empty")
        opts = qc.get("options")
        cidx = qc.get("correctIndex")
        if not isinstance(opts, list) or len(opts) < 2 or not all(is_nonempty_str(o) for o in opts):
            wa.schema_errors.append(f"{prefix}.quickCheck.options must have >= 2 non-empty strings")
        elif not isinstance(cidx, int) or isinstance(cidx, bool) or not (0 <= cidx < len(opts)):
            wa.bounds_errors.append(f"{prefix}.quickCheck.correctIndex={cidx!r} out of range 0..{len(opts)-1}")

    pd = lesson.get("protocolDrawer")
    if not isinstance(pd, dict):
        wa.schema_errors.append(f"{prefix}.protocolDrawer missing/non-dict")
    else:
        for k in ("drawerTitle", "protocolLabel", "monoPayload"):
            if not is_nonempty_str(pd.get(k)):
                wa.schema_errors.append(f"{prefix}.protocolDrawer.{k} missing/empty")
        if is_nonempty_str(pd.get("monoPayload")) and len(pd["monoPayload"].strip()) < 16:
            wa.substantive_errors.append(f"{prefix}.protocolDrawer.monoPayload too short")
        anns = pd.get("annotations")
        if not isinstance(anns, list) or not anns:
            wa.schema_errors.append(f"{prefix}.protocolDrawer.annotations must be non-empty list")
        else:
            for ai, ann in enumerate(anns):
                if not isinstance(ann, dict) or not all(is_nonempty_str(ann.get(k)) for k in ("marker", "label", "detail")):
                    wa.schema_errors.append(f"{prefix}.protocolDrawer.annotations[{ai}] invalid")

    ch = lesson.get("challenge")
    if not isinstance(ch, dict):
        wa.schema_errors.append(f"{prefix}.challenge missing/non-dict")
    else:
        arch = ch.get("archetype")
        if arch not in CANONICAL_ARCHETYPES:
            wa.tag_arch_errors.append(f"{prefix}.challenge.archetype={arch!r} invalid")
        else:
            wa.archetype_counts[arch] = wa.archetype_counts.get(arch, 0) + 1
        for k in ("instruction", "successCelebration"):
            if not is_nonempty_str(ch.get(k)):
                wa.schema_errors.append(f"{prefix}.challenge.{k} missing/empty")
        if not isinstance(ch.get("requiresExactOrder"), bool):
            wa.schema_errors.append(f"{prefix}.challenge.requiresExactOrder must be bool")
        items = ch.get("items")
        item_ids: list[str] = []
        if not isinstance(items, list) or len(items) < 2:
            wa.schema_errors.append(f"{prefix}.challenge.items must have >= 2 items")
        else:
            seen_iids: set[str] = set()
            for ii, it in enumerate(items):
                if not isinstance(it, dict) or not is_nonempty_str(it.get("id")) or not is_nonempty_str(it.get("label")):
                    wa.schema_errors.append(f"{prefix}.challenge.items[{ii}] missing id/label")
                    continue
                det = it.get("detail")
                if det is not None and not isinstance(det, str):
                    wa.schema_errors.append(f"{prefix}.challenge.items[{ii}].detail must be str|null")
                iid = it["id"]
                if iid in seen_iids:
                    wa.bounds_errors.append(f"{prefix}.challenge.items duplicate id {iid!r}")
                seen_iids.add(iid)
                item_ids.append(iid)
        cids = ch.get("correctItemIDs")
        if not isinstance(cids, list) or not cids or not all(is_nonempty_str(x) for x in cids):
            wa.bounds_errors.append(f"{prefix}.challenge.correctItemIDs must be non-empty string list")
        else:
            id_set = set(item_ids)
            for cid in cids:
                if cid not in id_set:
                    wa.bounds_errors.append(f"{prefix}.challenge.correctItemIDs orphan id {cid!r}")
        coach = ch.get("coaching")
        if not isinstance(coach, dict) or not all(is_nonempty_str(coach.get(k)) for k in ("whatHit", "prodBlast", "mantra")):
            wa.schema_errors.append(f"{prefix}.challenge.coaching missing whatHit/prodBlast/mantra")

    vc = lesson.get("vaultCard")
    if not isinstance(vc, dict):
        wa.schema_errors.append(f"{prefix}.vaultCard missing/non-dict")
    else:
        num = vc.get("number")
        if not isinstance(num, int) or isinstance(num, bool) or not (1 <= num <= 63):
            wa.schema_errors.append(f"{prefix}.vaultCard.number={num!r} not int in 1..63")
        for k in ("title", "oneLineMantra", "plainSummary", "protocolTemplate"):
            if not is_nonempty_str(vc.get(k)):
                wa.schema_errors.append(f"{prefix}.vaultCard.{k} missing/empty")
        chk = vc.get("productionChecklist")
        if not isinstance(chk, list) or len(chk) < 2 or not all(is_nonempty_str(x) for x in chk):
            wa.schema_errors.append(f"{prefix}.vaultCard.productionChecklist must have >= 2 non-empty strings")
        vtags = vc.get("tags")
        if not isinstance(vtags, list) or not vtags or not all(is_nonempty_str(t) for t in vtags):
            wa.schema_errors.append(f"{prefix}.vaultCard.tags must be non-empty string list")
        else:
            for t in vtags:
                if t not in CANONICAL_TAGS:
                    wa.tag_arch_errors.append(f"{prefix}.vaultCard.tags unknown tag {t!r}")

    evo = lesson.get("evolutionTip")
    if evo is not None:
        if not isinstance(evo, dict) or not all(
            is_nonempty_str(evo.get(k))
            for k in ("badgeMono", "title", "legacyBehavior", "modernStandard", "migrationAction")
        ):
            wa.evo_errors.append(f"{prefix} ({code}) malformed evolutionTip")
        elif isinstance(code, str):
            wa.evo_codes.add(code)
    elif isinstance(code, str) and code in REQUIRED_EVOLUTION_CODES:
        wa.evo_errors.append(f"{prefix} ({code}) missing required non-null evolutionTip")

    fsrs = lesson.get("fsrsSeed")
    if not isinstance(fsrs, dict):
        wa.schema_errors.append(f"{prefix}.fsrsSeed missing/non-dict")
    else:
        for k in ("cardId", "frontPrompt", "backAnswer", "protocolHint"):
            if not is_nonempty_str(fsrs.get(k)):
                wa.schema_errors.append(f"{prefix}.fsrsSeed.{k} missing/empty")
        ivs = fsrs.get("initialIntervalsDays")
        if (
            not isinstance(ivs, list)
            or len(ivs) < 2
            or not all(isinstance(x, int) and not isinstance(x, bool) and x > 0 for x in ivs)
            or any(ivs[i] >= ivs[i + 1] for i in range(len(ivs) - 1))
        ):
            wa.fsrs_errors.append(f"{prefix}.fsrsSeed.initialIntervalsDays={ivs!r} must be ascending positive ints")

    if code == "1.7" and isinstance(vc, dict) and vc.get("number") == 6:
        wa.copy_errors.append(f"{prefix} (1.7) has stale Round 1 card number #06 instead of #07")
