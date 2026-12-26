from __future__ import annotations

import json
from pathlib import Path
import re

from p1_p2_swift_lexer import SwiftFileEntry, find_matching_brace
from p1_p2_swift_rules import extract_paren_args

# ---------------------------------------------------------------------------
# Display P3 EOTF + CIE XYZ D65 WCAG 2.1 Contrast Gate (GAP-04 / E1)
# ---------------------------------------------------------------------------

WORLD_ACCENT_COLORSETS: tuple[str, ...] = (
    "Space01MCPAccent",
    "Space02SkillsAccent",
    "Space03A2AAccent",
    "Space04HarnessAccent",
    "Space05MultiAgentAccent",
    "Space06FrontierAccent",
    "Space07LangGraphAccent",
    "Space08PiDeepSeekAccent",
    "Space09CareerAccent",
)

BADGE_TONE_COLORSETS: tuple[str, ...] = WORLD_ACCENT_COLORSETS + (
    "StatusVerified",
    "StatusWarning",
    "StatusFault",
    "AccentTerracotta",
)


def p3_to_linear(c: float) -> float:
    """Display P3 / sRGB electro-optical transfer function (EOTF)."""
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def p3_luminance(rgb: tuple[float, float, float]) -> float:
    """CIE XYZ D65 relative luminance Y for Display P3 primaries."""
    r, g, b = (p3_to_linear(x) for x in rgb)
    return 0.2289745640697488 * r + 0.6917385218365064 * g + 0.079286914093745 * b


def wcag_contrast(y1: float, y2: float) -> float:
    """WCAG 2.1 relative contrast ratio."""
    hi, lo = (y1, y2) if y1 >= y2 else (y2, y1)
    return (hi + 0.05) / (lo + 0.05)


def _parse_component(val: object) -> float:
    s = str(val).strip()
    if s.lower().startswith("0x"):
        return int(s, 16) / 255.0
    v = float(s)
    return v / 255.0 if v > 1.0 else v


def _load_colorset_rgb(
    xcassets: Path, name: str
) -> tuple[dict[str, tuple[float, float, float]] | None, str | None]:
    p = xcassets / f"{name}.colorset" / "Contents.json"
    if not p.is_file():
        return None, f"Missing colorset {name}.colorset/Contents.json"
    try:
        data = json.loads(p.read_text(encoding="utf-8"))
        out: dict[str, tuple[float, float, float]] = {}
        for item in data.get("colors", []):
            comp = (item.get("color") or {}).get("components")
            if not isinstance(comp, dict):
                continue
            rgb = (
                _parse_component(comp["red"]),
                _parse_component(comp["green"]),
                _parse_component(comp["blue"]),
            )
            apps = item.get("appearances") or []
            is_dark = any(
                a.get("appearance") == "luminosity" and a.get("value") == "dark"
                for a in apps
            )
            out["dark" if is_dark else "light"] = rgb
        if "light" not in out or "dark" not in out:
            return None, f"{name}.colorset missing light or dark Display P3 RGB components"
        return out, None
    except Exception as exc:
        return None, f"{name}.colorset parse error: {exc}"


def _audit_raycast_squircle_icon(entries: dict[str, SwiftFileEntry]) -> list[str]:
    """Verify RaycastSquircleIconView uses colorScheme-aware Dark/Light icon foreground."""
    issues: list[str] = []
    icon = entries.get("AgentStudy/DesignSystem/RaycastSquircleIconView.swift")
    if icon is None or icon.lex is None:
        return ["Missing AgentStudy/DesignSystem/RaycastSquircleIconView.swift"]
    rcode = icon.lex.code
    if not re.search(r"@Environment\s*\(\s*\\\.colorScheme\s*\)", rcode):
        issues.append("RaycastSquircleIconView.swift must read @Environment(\\.colorScheme)")
    im = re.search(r"\bImage\s*\(\s*systemName\s*:[^)]*\)", rcode)
    if not im:
        issues.append("RaycastSquircleIconView.swift missing Image(systemName:)")
        return issues
    tail = rcode[im.end() : im.end() + 360].split("}", 1)[0]
    if re.search(r"\.\s*foregroundStyle\s*\(\s*(?:Color\s*\.\s*white|\.white)\s*\)", tail):
        issues.append(
            "RaycastSquircleIconView.swift hardcodes white icon foreground (fails Dark Mode WCAG 3.0:1)"
        )
        return issues
    fm = re.search(r"\.\s*foregroundStyle\s*\(", tail)
    if not fm:
        issues.append("RaycastSquircleIconView.swift Image(systemName:) missing .foregroundStyle(...)")
    else:
        fargs, _ = extract_paren_args(tail, fm.end() - 1)
        if "colorScheme" not in fargs or "SharedDesignTokens.canvasPrimary" not in fargs:
            issues.append(
                "RaycastSquircleIconView.swift must switch icon foreground on colorScheme to SharedDesignTokens.canvasPrimary in Dark Mode"
            )
    return issues


def _audit_world_act_switcher(entries: dict[str, SwiftFileEntry]) -> list[str]:
    """Verify WorldActSwitcherBarView shortBadge uses inkPrimary and worldPillBackground layers surfaceCard."""
    issues: list[str] = []
    sw = entries.get("AgentStudy/Features/PathMap/WorldActSwitcherBarView.swift")
    if sw is None or sw.lex is None:
        return ["Missing AgentStudy/Features/PathMap/WorldActSwitcherBarView.swift"]
    wcode = sw.lex.code
    tm = re.search(r"\bText\s*\(\s*act\.shortBadge\s*\)", wcode)
    if not tm:
        issues.append("WorldActSwitcherBarView.swift missing Text(act.shortBadge)")
    else:
        seg = wcode[tm.end() : tm.end() + 280]
        stop = len(seg)
        for pat in (r"\bText\s*\(", r"\}"):
            sm = re.search(pat, seg)
            if sm and sm.start() < stop:
                stop = sm.start()
        tail = seg[:stop]
        fm = re.search(r"\.\s*foregroundStyle\s*\(", tail)
        if not fm:
            issues.append("WorldActSwitcherBarView.swift Text(act.shortBadge) missing .foregroundStyle(...)")
        else:
            fargs, _ = extract_paren_args(tail, fm.end() - 1)
            if "activeAccent" in fargs or "palette.accent" in fargs:
                issues.append(
                    "WorldActSwitcherBarView.swift must not color act.shortBadge in activeAccent (fails Light Mode AA < 4.5:1)"
                )
            if "SharedDesignTokens.inkPrimary" not in fargs:
                issues.append(
                    "WorldActSwitcherBarView.swift must render act.shortBadge in SharedDesignTokens.inkPrimary"
                )

    wm = re.search(r"\bfunc\s+worldPillBackground\s*\([^)]*\)[^{]*\{", wcode)
    if not wm:
        issues.append("WorldActSwitcherBarView.swift missing worldPillBackground helper")
    else:
        wclose = find_matching_brace(wcode, wm.end() - 1)
        body = wcode[wm.end() : wclose] if wclose != -1 else wcode[wm.end() :]
        sel_m = re.search(r"\bif\s+isSelected\s*\{", body)
        if sel_m:
            sclose = find_matching_brace(body, sel_m.end() - 1)
            sel_body = body[sel_m.end() : sclose] if sclose != -1 else body[sel_m.end() :]
        else:
            sel_body = body
        if not re.search(r"\.\s*fill\s*\(\s*SharedDesignTokens\.surfaceCard\s*\)", sel_body):
            issues.append(
                "WorldActSwitcherBarView.swift worldPillBackground must layer opaque SharedDesignTokens.surfaceCard backdrop"
            )
        for am in re.finditer(r"\.\s*fill\s*\(\s*accent\s*\.\s*opacity\s*\(([^)]+)\)", sel_body):
            for num in re.findall(r"\b0?\.\d+\b", am.group(1)):
                if float(num) > 0.10 + 1e-9:
                    issues.append(
                        f"WorldActSwitcherBarView.swift worldPillBackground tint alpha {float(num):.2f} exceeds 0.10"
                    )
    return issues


def audit_display_p3_wcag_contrast(
    root: Path, entries: dict[str, SwiftFileEntry]
) -> list[str]:
    """Verify badge/icon/switcher structures & Display P3 CIE XYZ WCAG 2.1 ratios across all 13 tones."""
    issues: list[str] = []
    badge = entries.get("AgentStudy/DesignSystem/SemanticStatusBadgeView.swift")
    max_tint_alpha = 0.10
    if badge is None or badge.lex is None:
        issues.append("Missing AgentStudy/DesignSystem/SemanticStatusBadgeView.swift")
    else:
        bcode = badge.lex.code
        tm = re.search(r"\bText\s*\([^)]*\)", bcode)
        if not tm:
            issues.append("SemanticStatusBadgeView.swift missing Text(...) label")
        else:
            tail = bcode[tm.end() : tm.end() + 260].split("}", 1)[0]
            if not re.search(
                r"\.\s*foregroundStyle\s*\(\s*SharedDesignTokens\.inkPrimary\s*\)", tail
            ):
                issues.append(
                    "SemanticStatusBadgeView must render Text(label) in SharedDesignTokens.inkPrimary"
                )
        if not re.search(r"\.\s*fill\s*\(\s*SharedDesignTokens\.surfaceCard\s*\)", bcode):
            issues.append(
                "SemanticStatusBadgeView must layer opaque SharedDesignTokens.surfaceCard backdrop"
            )
        fill_alphas: list[float] = []
        for fm in re.finditer(
            r"\.\s*fill\s*\(\s*tint\s*\.\s*opacity\s*\(([^)]+)\)", bcode
        ):
            for num in re.findall(r"\b0?\.\d+\b", fm.group(1)):
                fill_alphas.append(float(num))
        if not fill_alphas:
            issues.append("SemanticStatusBadgeView missing calibrated tint.opacity(<= 0.10) fill")
        else:
            worst_a = max(fill_alphas)
            if worst_a > 0.10 + 1e-9:
                issues.append(f"SemanticStatusBadgeView tint fill alpha {worst_a:.2f} exceeds 0.10")
            max_tint_alpha = max(0.10, worst_a)

    issues.extend(_audit_raycast_squircle_icon(entries))
    issues.extend(_audit_world_act_switcher(entries))

    xc = root / "AgentStudy" / "Resources" / "Assets.xcassets"
    needed = (
        "SurfaceCard",
        "SurfaceInset",
        "CanvasPrimary",
        "InkPrimary",
        "InkSecondary",
    ) + BADGE_TONE_COLORSETS
    palette: dict[str, dict[str, tuple[float, float, float]]] = {}
    for cname in needed:
        rgb_map, err = _load_colorset_rgb(xc, cname)
        if err or rgb_map is None:
            issues.append(err or f"Failed to load {cname}")
        else:
            palette[cname] = rgb_map
    if len(palette) < len(needed):
        return issues

    sc, si, cp = palette["SurfaceCard"], palette["SurfaceInset"], palette["CanvasPrimary"]
    ip, isec, at = palette["InkPrimary"], palette["InkSecondary"], palette["AccentTerracotta"]

    for tone in BADGE_TONE_COLORSETS:
        tc = palette[tone]
        for mode in ("light", "dark"):
            fg, bg, ink = tc[mode], sc[mode], ip[mode]
            y_ink, y_fg = p3_luminance(ink), p3_luminance(fg)
            cg = tuple(fg[i] * max_tint_alpha + bg[i] * (1.0 - max_tint_alpha) for i in range(3))
            yg = p3_luminance(cg)
            cl = tuple(
                p3_to_linear(fg[i]) * max_tint_alpha + p3_to_linear(bg[i]) * (1.0 - max_tint_alpha)
                for i in range(3)
            )
            yl = 0.2289745640697488 * cl[0] + 0.6917385218365064 * cl[1] + 0.079286914093745 * cl[2]
            for kind, y_bg in (("gamma", yg), ("linear", yl)):
                ct = wcag_contrast(y_ink, y_bg)
                ci = wcag_contrast(y_fg, y_bg)
                if ct < 4.5:
                    issues.append(f"Display P3 text contrast {tone} ({mode}/{kind})={ct:.2f}:1 < 4.5:1")
                if ci < 3.0:
                    issues.append(f"Display P3 icon contrast {tone} ({mode}/{kind})={ci:.2f}:1 < 3.0:1")

    y_cp_dark = p3_luminance(cp["dark"])
    for tone in WORLD_ACCENT_COLORSETS:
        c_dark_icon = wcag_contrast(y_cp_dark, p3_luminance(palette[tone]["dark"]))
        if c_dark_icon < 3.0:
            issues.append(
                f"Display P3 Dark Mode CanvasPrimary on {tone}={c_dark_icon:.2f}:1 < 3.0:1"
            )
        c_light_icon = wcag_contrast(1.0, p3_luminance(palette[tone]["light"]))
        if c_light_icon < 3.0:
            issues.append(
                f"Display P3 Light Mode White on {tone}={c_light_icon:.2f}:1 < 3.0:1"
            )

    for mode in ("light", "dark"):
        c_sec = wcag_contrast(p3_luminance(isec[mode]), p3_luminance(si[mode]))
        if c_sec < 4.5:
            issues.append(f"InkSecondary on SurfaceInset ({mode})={c_sec:.2f}:1 < 4.5:1")
    c_cta_l = wcag_contrast(p3_luminance(ip["light"]), p3_luminance(at["light"]))
    c_cta_d = wcag_contrast(p3_luminance(cp["dark"]), p3_luminance(at["dark"]))
    if c_cta_l < 4.5:
        issues.append(f"Terracotta CTA Light (InkPrimary)={c_cta_l:.2f}:1 < 4.5:1")
    if c_cta_d < 4.5:
        issues.append(f"Terracotta CTA Dark (CanvasPrimary)={c_cta_d:.2f}:1 < 4.5:1")
    return issues
