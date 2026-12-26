from __future__ import annotations

from pathlib import Path
from typing import Callable


def build_direction_e_svg() -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 760" width="1200" height="760">\n'
        '  <rect x="0" y="0" width="1200" height="760" rx="28" fill="#161618"/>\n'
        '  <g id="direction-e-board">\n'
        '    <rect x="32" y="32" width="1136" height="696" rx="22" fill="#1F1F24" stroke="#E87452" stroke-width="2"/>\n'
        '    <rect x="64" y="108" width="520" height="270" rx="16" fill="#2A2A32"/>\n'
        '    <rect x="616" y="108" width="520" height="270" rx="16" fill="#2A2A32"/>\n'
        '    <rect x="64" y="408" width="520" height="284" rx="16" fill="#2A2A32"/>\n'
        '    <rect x="616" y="408" width="520" height="284" rx="16" fill="#2A2A32"/>\n'
        '    <rect x="190" y="164" width="260" height="44" rx="22" fill="#161618" stroke="#E87452" stroke-width="2"/>\n'
        '    <circle cx="224" cy="186" r="10" fill="#E87452"/>\n'
        '    <circle cx="416" cy="186" r="10" fill="#3CC495"/>\n'
        '    <rect x="110" y="242" width="420" height="96" rx="18" fill="#161618" stroke="#3CC495" stroke-width="2"/>\n'
        '    <rect x="656" y="164" width="132" height="132" rx="20" fill="#F7F5F0"/>\n'
        '    <rect x="808" y="164" width="288" height="132" rx="20" fill="#161618" stroke="#F0A432" stroke-width="2"/>\n'
        '    <rect x="108" y="476" width="432" height="168" rx="16" fill="#161618" stroke="#E87452" stroke-width="2"/>\n'
        '    <rect x="656" y="476" width="440" height="72" rx="36" fill="#161618" stroke="#3CC495" stroke-width="2"/>\n'
        '    <line x1="64" y1="88" x2="1136" y2="88" stroke="#2A2A32" stroke-width="2"/>\n'
        '    <path d="M132 560 L196 520 L260 572 L340 508 L440 560" stroke="#E87452" stroke-width="4" fill="none"/>\n'
        '    <text x="64" y="72" fill="#F4F4F6" font-family="-apple-system, SF Pro, sans-serif" font-size="24">方向 E · 一源双轨：定制小组件 + iPhone 17 灵动岛 + Lottie 动效工作室</text>\n'
        '    <text x="88" y="144" fill="#E87452" font-family="SF Mono, ui-monospace, monospace" font-size="16">Phone-Specific Dynamic Island (Compact / Minimal / Expanded / Lock Screen)</text>\n'
        '    <text x="640" y="144" fill="#F0A432" font-family="SF Mono, ui-monospace, monospace" font-size="16">6 Custom WidgetKit Families (Small..Inline + iOS 18 Tinted)</text>\n'
        '    <text x="88" y="446" fill="#E87452" font-family="SF Mono, ui-monospace, monospace" font-size="16">Track A: LottieMotionKit (Main App Only, .lottie &lt;= 45KB)</text>\n'
        '    <text x="640" y="446" fill="#3CC495" font-family="SF Mono, ui-monospace, monospace" font-size="16">Track B: AgentStudyWidget (ZERO Lottie, 30MB RAM, 4KB Cap)</text>\n'
        '    <text x="688" y="518" fill="#F4F4F6" font-family="-apple-system, SF Pro, sans-serif" font-size="16">iPad Pro 10.5&quot; (iPadOS 17.7) Floating Live Study Pill Fallback</text>\n'
        '  </g>\n'
        '</svg>\n'
    )


def build_direction_e_fixture(
    design_dir: Path,
    html_shell_fn: Callable[[str, str, str], str],
) -> None:
    (design_dir / "assets" / "direction-e-board.svg").write_text(
        build_direction_e_svg(), encoding="utf-8"
    )

    de_body = (
        '    <section class="shell-card">\n'
        '      <h1>方向 E：定制小组件（Custom Widgets）、手机专属灵动岛（Dynamic Island）与 Lottie 动效工作室</h1>\n'
        '      <p>严守诚实“一源双轨（Single-Source Dual-Track）”架构：轨道 A 在主 App 内以 <code>LottieMotionKit</code>（<code>airbnb/lottie-spm</code>，单包 &lt;= 45 KB，支持 <code>Reduce Motion</code> 静态关键帧回退）驱动页面定制动效；轨道 B 在 <code>AgentStudyWidget</code> 与灵动岛扩展中严格执行 <strong>ZERO Lottie（零 Lottie / 禁用 Lottie / 无 UIViewRepresentable）</strong>，守住 <code>30 MB</code> Jetsam 内存红线与 <code>4 KB</code>（安全目标 <code>2.5 KB</code>）ActivityKit 载荷上限。</p>\n'
        '      <nav aria-label="同级方向导航">\n'
        '        <a href="./direction-a-craft-notebook.html">方向 A</a> ·\n'
        '        <a href="./direction-b-duolingo-quest.html">方向 B</a> ·\n'
        '        <a href="./direction-c-bento-harness-lab.html">方向 C</a> ·\n'
        '        <a href="./direction-d-flash-clinic.html">方向 D</a>\n'
        '      </nav>\n'
        '    </section>\n'
        '    <section class="shell-card">\n'
        '      <h2>面板一：iPhone 17（402×874 · iOS 26）手机专属灵动岛 4 形态 × 4 工作流</h2>\n'
        '      <div>\n'
        '        <button type="button" class="cta-btn" data-surface="compact" aria-pressed="true">Compact Leading/Trailing（紧凑双侧）</button>\n'
        '        <button type="button" class="cta-btn" data-surface="minimal" aria-pressed="false">Minimal（极简圆标）</button>\n'
        '        <button type="button" class="cta-btn" data-surface="expanded" aria-pressed="false">Expanded（长按展开）</button>\n'
        '        <button type="button" class="cta-btn" data-surface="lockscreen" aria-pressed="false">Lock Screen &amp; StandBy（锁屏与待机）</button>\n'
        '      </div>\n'
        '      <div>\n'
        '        <button type="button" class="cta-btn" data-wf="microLessonPomodoro">微课番茄钟（microLessonPomodoro）</button>\n'
        '        <button type="button" class="cta-btn" data-wf="emergencyClinic30s">30 秒急诊抢救（emergencyClinic30s）</button>\n'
        '        <button type="button" class="cta-btn" data-wf="traceDebugRunner">轨迹调试步进（traceDebugRunner · ReAct / LangGraph / PiAgent / DeepSeek）</button>\n'
        '        <button type="button" class="cta-btn" data-wf="dailyStreakRescue">深夜火花护盾抢救（dailyStreakRescue）</button>\n'
        '      </div>\n'
        '      <div class="inset-well" id="islandStage">当前灵动岛预览：Compact 紧凑态 · microLessonPomodoro（剩余 03:45）</div>\n'
        '      <article class="inset-well">\n'
        '        <h3>并排对照：iPad Pro 10.5&quot;（iPadOS 17.7 · 834×1112 · Touch ID · 无灵动岛）优雅降级视图</h3>\n'
        '        <p>因老款 iPad Pro 10.5&quot;（iPadOS 17.7）无灵动岛硬件，系统自动降级为 <strong>Lock Screen 锁屏实时活动卡片</strong> + 解锁通知横幅，并在主 App 内常驻 <strong>应用内悬浮学习胶囊（In-App Floating Live Study Pill）</strong> 保持学习节奏不断档。</p>\n'
        '      </article>\n'
        '    </section>\n'
        '    <section class="shell-card">\n'
        '      <h2>面板二：全 6 种定制桌面与锁屏小组件（Custom Widgets Gallery）</h2>\n'
        '      <p>完整覆盖桌面 <code>systemSmall</code>（小号）、<code>systemMedium</code>（中号）、<code>systemLarge</code>（大号）及锁屏 <code>accessoryCircular</code>（圆形）、<code>accessoryRectangular</code>（矩形）、<code>accessoryInline</code>（行内），均由纯 SwiftUI + <code>AppIntent</code> 驱动。</p>\n'
        '      <div>\n'
        '        <button type="button" class="cta-btn" id="widgetFlipBtn" aria-pressed="false">AppIntent 交互翻面（Flip Flashcard）</button>\n'
        '        <button type="button" class="cta-btn" id="widgetSkinBtn">切换定制皮肤（Warm Paper / Carbon / Terracotta）</button>\n'
        '        <button type="button" class="cta-btn" id="tintedToggleBtn" aria-pressed="false">iOS 18+ Tinted / Accented 着色模式预览（widgetAccentedRenderingMode）</button>\n'
        '      </div>\n'
        '      <div class="inset-well" id="widgetStage">小组件预览：systemMedium 暖纸皮肤 · 正面：DeepSeek reasoning_content 跨轮为何触发 HTTP 400？</div>\n'
        '    </section>\n'
        '    <section class="shell-card">\n'
        '      <h2>面板三：定制页面 UI 与 Lottie 动效编排台 + 一源双轨预算体检</h2>\n'
        '      <div>\n'
        '        <button type="button" class="cta-btn" data-lottie="mastery_stamp">mastery_stamp 通关印章</button>\n'
        '        <button type="button" class="cta-btn" data-lottie="streak_flame">streak_flame 连胜火花</button>\n'
        '        <button type="button" class="cta-btn" data-lottie="shield_crystallize">shield_crystallize 护盾结晶</button>\n'
        '        <button type="button" class="cta-btn" data-lottie="packet_flow">packet_flow 协议封包</button>\n'
        '        <button type="button" class="cta-btn" data-lottie="clinic_diagnosis">clinic_diagnosis 急诊脉搏</button>\n'
        '      </div>\n'
        '      <div>\n'
        '        <button type="button" class="cta-btn" id="lottiePlayBtn" aria-pressed="true">播放 / 暂停（Play/Pause）</button>\n'
        '        <button type="button" class="cta-btn" id="lottieSpeedBtn">倍速：1x / 1.5x / 0.5x</button>\n'
        '        <button type="button" class="cta-btn" id="reduceMotionBtn" aria-pressed="false">模拟 Reduce Motion（减弱动态效果 → 静态关键帧）</button>\n'
        '        <label for="lottieScrubber">动效时间轴（0% - 100%）：</label>\n'
        '        <input type="range" id="lottieScrubber" min="0" max="100" value="40">\n'
        '      </div>\n'
        '      <details open>\n'
        '        <summary>一源双轨预算体检（Dual-Track Budget Inspector）</summary>\n'
        '        <p>轨道 A（主 App 专用 LottieMotionKit）：.lottie v2 纯矢量 &lt;= 45 KB，0 PNG，A10X 缓存 &lt;= 12；轨道 B（AgentStudyWidget / Dynamic Island 零 Lottie）：30 MB RAM 上限，4 KB（2.5 KB 安全目标）载荷上限，&lt;= 2s 过渡。</p>\n'
        '      </details>\n'
        '      <p id="dirEFeedback" aria-live="polite">当前激活：mastery_stamp（40% 关键帧） · 轨道 B 扩展严格执行 0 Lottie 铁律。</p>\n'
        '      <img src="./assets/direction-e-board.svg" alt="方向 E 静态视觉参考板" width="360">\n'
        '    </section>'
    )

    de_js = (
        '    const islandStage = document.getElementById("islandStage");\n'
        '    const widgetStage = document.getElementById("widgetStage");\n'
        '    const fbE = document.getElementById("dirEFeedback");\n'
        '    let curSurface = "compact";\n'
        '    let curWf = "microLessonPomodoro";\n'
        '    let flipped = false;\n'
        '    let tinted = false;\n'
        '    let reduceMotion = false;\n'
        '    document.querySelectorAll("[data-surface]").forEach((btn) => {\n'
        '      btn.addEventListener("click", () => {\n'
        '        curSurface = btn.getAttribute("data-surface") || "compact";\n'
        '        islandStage.textContent = "灵动岛形态：" + curSurface + " · 工作流：" + curWf;\n'
        '        fbE.textContent = "已切换灵动岛至 " + curSurface + " 形态";\n'
        '      });\n'
        '    });\n'
        '    document.querySelectorAll("[data-wf]").forEach((btn) => {\n'
        '      btn.addEventListener("click", () => {\n'
        '        curWf = btn.getAttribute("data-wf") || "microLessonPomodoro";\n'
        '        islandStage.textContent = "灵动岛形态：" + curSurface + " · 工作流：" + curWf;\n'
        '        fbE.textContent = "已切换学习工作流：" + curWf;\n'
        '      });\n'
        '    });\n'
        '    document.getElementById("widgetFlipBtn").addEventListener("click", () => {\n'
        '      flipped = !flipped;\n'
        '      widgetStage.textContent = flipped ? "背面答案：新用户回合必须清空剥离 reasoning_content！" : "正面问题：DeepSeek reasoning_content 跨轮为何 HTTP 400？";\n'
        '    });\n'
        '    document.getElementById("tintedToggleBtn").addEventListener("click", () => {\n'
        '      tinted = !tinted;\n'
        '      fbE.textContent = "iOS 18+ Tinted 模式：" + (tinted ? "已开启着色渲染" : "标准全彩渲染");\n'
        '    });\n'
        '    document.getElementById("reduceMotionBtn").addEventListener("click", () => {\n'
        '      reduceMotion = !reduceMotion;\n'
        '      fbE.textContent = reduceMotion ? "Reduce Motion 已开启：回退静态关键帧，0 位移抖动" : "标准动效模式：Lottie CoreAnimation 硬件渲染";\n'
        '    });\n'
        '    document.querySelectorAll("[data-lottie]").forEach((btn) => {\n'
        '      btn.addEventListener("click", () => {\n'
        '        fbE.textContent = "主 App Lottie 资产预览：" + btn.getAttribute("data-lottie") + "（扩展层严禁 Lottie）";\n'
        '      });\n'
        '    });'
    )

    de_html = html_shell_fn("方向 E · 定制小组件、灵动岛与 Lottie 工作室", de_body, de_js).replace(
        "  </style>",
        "    .e-shell { max-inline-size: 82rem; margin-inline: auto; padding-inline: var(--space-2); }\n"
        "    .e-chip { display: inline-flex; align-items: center; gap: 6px; }\n"
        "  </style>",
        1,
    )
    (design_dir / "direction-e-widgets-island-lottie.html").write_text(
        de_html,
        encoding="utf-8",
    )
