import SwiftUI

/// Interactive Token Budget & Context Engineering mini-game ("Token 预算与上下文裁剪室")
/// teaching prompt prefix caching, lazy MCP loading, compact JSON, history compression, and RAG Top-K.
public struct ContextBudgetGameView: View {
    private let onDrillPassed: (@MainActor () -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    @State private var roundIndex: Int = 0
    @State private var config: ContextTuningConfig = ContextBudgetRound.rounds[0].initialConfig
    @State private var submittedVerdict: BudgetTestVerdict?
    @State private var passedRounds: Set<Int> = []
    @State private var reportedRounds: Set<Int> = []
    @State private var selectionHapticCount: Int = 0
    @State private var successHapticCount: Int = 0
    @State private var warningHapticCount: Int = 0

    public init(onDrillPassed: (@MainActor () -> Void)? = nil) {
        self.onDrillPassed = onDrillPassed
    }

    public var body: some View {
        let round = activeRound
        let palette = SharedDesignTokens.spacePalette(for: PillarID.productionEngineering.rawValue)
        let metrics = round.evaluate(config)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            roundHeaderCard(round: round, accent: palette.accent)
            liveDashboardCard(round: round, metrics: metrics, accent: palette.accent)
            controlsCard(round: round, accent: palette.accent)
            if let verdict = submittedVerdict {
                verdictFeedbackCard(verdict: verdict, accent: palette.accent)
            }
            bottomActionRow(accent: palette.accent)
        }
        .sensoryFeedback(.selection, trigger: selectionHapticCount)
        .sensoryFeedback(.success, trigger: successHapticCount)
        .sensoryFeedback(.warning, trigger: warningHapticCount)
    }

    private var activeRound: ContextBudgetRound {
        let rounds = ContextBudgetRound.rounds
        return rounds[min(max(roundIndex, 0), rounds.count - 1)]
    }

    private func roundHeaderCard(round: ContextBudgetRound, accent: Color) -> some View {
        let total = ContextBudgetRound.rounds.count
        let cleared = passedRounds.contains(roundIndex)
        let badge = SemanticStatusBadgeView(
            label: cleared ? "第 \(roundIndex + 1)/\(total) 关 · 已通关" : "第 \(roundIndex + 1)/\(total) 关",
            tone: cleared ? .verified : .accent(accent),
            systemImage: cleared ? "checkmark.seal.fill" : "slider.horizontal.3"
        )
        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { badge; Spacer(minLength: SharedDesignTokens.Space.xs8); roundStepperButtons(total: total) }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { badge; roundStepperButtons(total: total) }
                }
                Text(round.title).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                Text(round.brief).font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func roundStepperButtons(total: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            stepperButton(symbol: "chevron.left", label: "上一关", disabled: roundIndex == 0, shape: shape, action: previousRound)
            stepperButton(symbol: "chevron.right", label: "下一关", disabled: roundIndex >= total - 1, shape: shape, action: nextRound)
        }
    }

    private func stepperButton(
        symbol: String,
        label: String,
        disabled: Bool,
        shape: RoundedRectangle,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.surfaceInset) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(disabled)
        .accessibilityLabel(label)
    }

    private func liveDashboardCard(round: ContextBudgetRound, metrics: BudgetMetrics, accent: Color) -> some View {
        let tokenRatio = Double(metrics.tokens) / Double(round.maxTokens)
        let tokenColor: Color = !metrics.tokensPass ? SharedDesignTokens.statusFault : (tokenRatio >= 0.85 ? SharedDesignTokens.statusWarning : SharedDesignTokens.statusVerified)
        let costColor: Color = metrics.costPass ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault
        let accColor: Color = metrics.accuracyPass ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault
        let cacheBadge = SemanticStatusBadgeView(
            label: "KV-Cache 命中 \(metrics.cacheHitPercent)%",
            tone: metrics.cacheHitPercent >= 70 ? .verified : (metrics.cacheHitPercent == 0 ? .fault : .warning),
            systemImage: "bolt.horizontal.circle.fill"
        )

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text("实时预算仪表盘").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkSecondary)
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        cacheBadge
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text("实时预算仪表盘").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkSecondary)
                        cacheBadge
                    }
                }

                metricGaugeRow(title: "Token 水位", valueText: "\(metrics.tokens) / \(round.maxTokens)", ratio: min(1.0, max(0.05, tokenRatio)), barColor: tokenColor, isPassed: metrics.tokensPass)
                metricGaugeRow(title: "单次费用", valueText: String(format: "$%.3f / $%.3f", metrics.costUSD, round.maxCostUSD), ratio: min(1.0, max(0.05, metrics.costUSD / round.maxCostUSD)), barColor: costColor, isPassed: metrics.costPass)
                metricGaugeRow(title: "回答准确度", valueText: "\(metrics.accuracyPercent)%（目标 ≥\(round.minAccuracy)%）", ratio: min(1.0, max(0.05, Double(metrics.accuracyPercent) / 100.0)), barColor: accColor, isPassed: metrics.accuracyPass)

                if metrics.allPassed {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(SharedDesignTokens.statusVerified)
                        Text("三项指标全部绿灯！点击下方「部署实测」验收通关。")
                            .font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(SharedDesignTokens.Space.xs8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background { RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous).fill(accent.opacity(0.08)) }
                }
            }
        }
    }

    private func metricGaugeRow(title: String, valueText: String, ratio: Double, barColor: Color, isPassed: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: isPassed ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(SharedTypography.footnote).foregroundStyle(barColor).accessibilityHidden(true)
                Text(title).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text(valueText).font(SharedTypography.protocolBadge).monospacedDigit()
                    .foregroundStyle(isPassed ? SharedDesignTokens.inkPrimary : SharedDesignTokens.statusFault)
            }
            ZStack(alignment: .leading) {
                shape.fill(SharedDesignTokens.surfaceInset).overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                shape.fill(barColor).scaleEffect(x: ratio, y: 1, anchor: .leading)
                    .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: ratio)
            }
            .frame(height: 10)
            .accessibilityHidden(true)
        }
    }

    private func controlsCard(round: ContextBudgetRound, accent: Color) -> some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text("上下文模块调参（每次切换实时刷新上方仪表盘）")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkSecondary)

                toggleRow(
                    symbol: "pin.square.fill",
                    title: round.systemPromptToggleTitle,
                    subtitle: config.systemPromptAtHead ? "静态指令固定在前缀，最大化 KV-Cache 复用" : "动态内容混在开头，缓存前缀每轮失效",
                    isOn: bindingFor(\.systemPromptAtHead),
                    accent: accent
                )
                toggleRow(
                    symbol: "wrench.and.screwdriver.fill",
                    title: "MCP 15 工具按需延迟加载",
                    subtitle: config.lazyMcpTools ? "仅暴露工具目录与按需 Schema，大幅减脂" : "一次性塞入全部 15 个工具完整 JSON Schema",
                    isOn: bindingFor(\.lazyMcpTools),
                    accent: accent
                )
                toggleRow(
                    symbol: "curlybraces",
                    title: "JSON 载荷去缩进压缩",
                    subtitle: config.compactJson ? "单行紧凑 JSON，消除无意义空白与换行 Token" : "保留 4 空格美化缩进，额外消耗上下文空间",
                    isOn: bindingFor(\.compactJson),
                    accent: accent
                )
                toggleRow(
                    symbol: "text.redaction",
                    title: "历史对话滚动摘要压缩",
                    subtitle: config.summarizeHistory ? "将早期轮次压缩为结构化事实锚点" : "保留全部原始多轮对话记录",
                    isOn: bindingFor(\.summarizeHistory),
                    accent: accent
                )

                Divider()

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    Text("RAG 召回文档数（Top-K）").font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        ForEach([3, 8, 15], id: \.self) { value in topKButton(value: value, accent: accent) }
                    }
                }
            }
        }
    }

    private func toggleRow(symbol: String, title: String, subtitle: String, isOn: Binding<Bool>, accent: Color) -> some View {
        Toggle(isOn: isOn) {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: symbol).font(SharedTypography.cardTitle)
                    .foregroundStyle(isOn.wrappedValue ? accent : SharedDesignTokens.inkSecondary)
                    .frame(minWidth: 24).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                    Text(subtitle).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(accent)
        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
    }

    private func topKButton(value: Int, accent: Color) -> some View {
        let isSelected = config.ragTopK == value
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let caption = value == 3 ? "省 Token" : (value == 8 ? "均衡推荐" : "易噪声")

        return Button(action: { selectTopK(value) }) {
            VStack(spacing: 2) {
                Text("Top-\(value)").font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                Text(caption).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
            .padding(.vertical, SharedDesignTokens.Space.xxs4)
            .background {
                if isSelected {
                    ZStack { shape.fill(SharedDesignTokens.surfaceCard); shape.fill(accent.opacity(0.10)) }
                } else {
                    shape.fill(SharedDesignTokens.surfaceInset)
                }
            }
            .overlay {
                shape.strokeBorder(isSelected ? accent : SharedDesignTokens.borderHairline, lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1)
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func verdictFeedbackCard(verdict: BudgetTestVerdict, accent: Color) -> some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: verdict.passed ? "部署实测通过" : "实测拦截 · 发现瓶颈", tone: verdict.passed ? .verified : .fault)
                Text(verdict.headline).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                Text(verdict.detail).font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
                Text("工程要点：\(verdict.takeaway)")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(verdict.passed ? SharedDesignTokens.statusVerified : accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func bottomActionRow(accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let passed = submittedVerdict?.passed == true
        let isLast = roundIndex >= ContextBudgetRound.rounds.count - 1
        let primaryLabel = passed ? (isLast ? "全部通关 · 再玩一轮" : "进入下一关") : "部署实测"
        let buttonFace = PathUnitVisualPalette.palette(for: .productionEngineering).face

        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Button(action: resetCurrentRound) {
                Text("重置本关")
                    .font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget).padding(.horizontal, SharedDesignTokens.Space.sm16)
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            }
            .buttonStyle(TactilePressButtonStyle())

            Button(action: handlePrimaryAction) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: passed ? "arrow.right.circle.fill" : "play.circle.fill")
                    Text(primaryLabel).font(SharedTypography.subheadline.weight(.bold))
                }
                .foregroundStyle(passed ? SharedDesignTokens.onStatusForeground(for: colorScheme) : Color.white)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .background { shape.fill(passed ? SharedDesignTokens.statusVerified : buttonFace) }
            }
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    private func bindingFor(_ keyPath: WritableKeyPath<ContextTuningConfig, Bool>) -> Binding<Bool> {
        Binding(
            get: { config[keyPath: keyPath] },
            set: { newValue in
                withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                    config[keyPath: keyPath] = newValue
                    submittedVerdict = nil
                }
                selectionHapticCount += 1
            }
        )
    }

    private func selectTopK(_ value: Int) {
        guard config.ragTopK != value else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            config.ragTopK = value
            submittedVerdict = nil
        }
        selectionHapticCount += 1
    }

    private func handlePrimaryAction() {
        if submittedVerdict?.passed == true {
            if roundIndex < ContextBudgetRound.rounds.count - 1 {
                switchRound(to: roundIndex + 1)
            } else {
                passedRounds.removeAll()
                switchRound(to: 0)
            }
            return
        }
        let verdict = activeRound.diagnose(config)
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { submittedVerdict = verdict }
        if verdict.passed {
            passedRounds.insert(roundIndex)
            successHapticCount += 1
            let isFullVictory = passedRounds.count >= ContextBudgetRound.rounds.count
            SoundEffectEngine.shared.play(isFullVictory ? .lessonComplete : .answerCorrect)
            if !reportedRounds.contains(roundIndex) {
                reportedRounds.insert(roundIndex)
                onDrillPassed?()
            }
        } else {
            warningHapticCount += 1
            SoundEffectEngine.shared.play(.answerGentleMiss)
        }
    }

    private func resetCurrentRound() { switchRound(to: roundIndex) }
    private func previousRound() { if roundIndex > 0 { switchRound(to: roundIndex - 1) } }
    private func nextRound() { if roundIndex < ContextBudgetRound.rounds.count - 1 { switchRound(to: roundIndex + 1) } }

    private func switchRound(to target: Int) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            roundIndex = target
            config = ContextBudgetRound.rounds[target].initialConfig
            submittedVerdict = nil
        }
        selectionHapticCount += 1
    }
}

private struct ContextTuningConfig: Equatable, Sendable {
    var systemPromptAtHead: Bool
    var lazyMcpTools: Bool
    var compactJson: Bool
    var summarizeHistory: Bool
    var ragTopK: Int
}

private struct BudgetMetrics: Sendable {
    let tokens: Int
    let costUSD: Double
    let accuracyPercent: Int
    let cacheHitPercent: Int
    let tokensPass: Bool
    let costPass: Bool
    let accuracyPass: Bool
    var allPassed: Bool { tokensPass && costPass && accuracyPass }
}

private struct BudgetTestVerdict: Sendable {
    let passed: Bool
    let headline: String
    let detail: String
    let takeaway: String
}

private struct ContextBudgetRound: Sendable {
    let id: String
    let title: String
    let brief: String
    let systemPromptToggleTitle: String
    let maxTokens: Int
    let maxCostUSD: Double
    let minAccuracy: Int
    let baseTokens: Int
    let baseAccuracy: Int
    let fullMcpTokens: Int
    let lazyMcpTokens: Int
    let fullMcpAccDelta: Int
    let lazyMcpAccDelta: Int
    let prettyJsonTokens: Int
    let compactJsonTokens: Int
    let fullHistoryTokens: Int
    let summaryHistoryTokens: Int
    let ratePer1KUSD: Double
    let cacheDiscountFactor: Double
    let maxCacheHitPercent: Int
    let initialConfig: ContextTuningConfig
    let successTakeaway: String

    func evaluate(_ cfg: ContextTuningConfig) -> BudgetMetrics {
        let totalTokens = baseTokens + (cfg.systemPromptAtHead ? 0 : 250) + (cfg.lazyMcpTools ? lazyMcpTokens : fullMcpTokens)
            + (cfg.compactJson ? compactJsonTokens : prettyJsonTokens) + (cfg.summarizeHistory ? summaryHistoryTokens : fullHistoryTokens)
            + (cfg.ragTopK == 3 ? 1_000 : (cfg.ragTopK == 8 ? 2_000 : 3_900))
        let accuracy = min(99, max(55, baseAccuracy + (cfg.systemPromptAtHead ? 2 : -3) + (cfg.lazyMcpTools ? lazyMcpAccDelta : fullMcpAccDelta)
            + (cfg.summarizeHistory ? 0 : 1) + (cfg.ragTopK == 3 ? -6 : (cfg.ragTopK == 8 ? 5 : -1))))
        let cacheHit = cfg.systemPromptAtHead ? maxCacheHitPercent : 0
        let cost = (Double(totalTokens) / 1000.0) * ratePer1KUSD * (1.0 - cacheDiscountFactor * (Double(cacheHit) / 100.0))
        return BudgetMetrics(tokens: totalTokens, costUSD: cost, accuracyPercent: accuracy, cacheHitPercent: cacheHit,
                             tokensPass: totalTokens <= maxTokens, costPass: cost <= maxCostUSD + 0.0005, accuracyPass: accuracy >= minAccuracy)
    }

    func diagnose(_ cfg: ContextTuningConfig) -> BudgetTestVerdict {
        let m = evaluate(cfg)
        if m.allPassed {
            return BudgetTestVerdict(passed: true, headline: "上下文精简达标：\(m.tokens) Tokens · \(String(format: "$%.3f", m.costUSD)) · 准确度 \(m.accuracyPercent)%",
                                     detail: "你成功在窗口容量、账单预算与回答质量之间找到了生产级平衡点。", takeaway: successTakeaway)
        }
        if !cfg.systemPromptAtHead {
            return BudgetTestVerdict(passed: false, headline: "KV-Cache 命中率跌到 0%，费用暴涨！",
                                     detail: "把动态时间戳放进 System Prompt 开头会破坏前缀哈希，导致每轮重新预填充，费用飙升至 \(String(format: "$%.3f", m.costUSD))。",
                                     takeaway: "永远把稳定不变的 System 指令固定在 Prompt 头部，动态变量放到尾部。")
        }
        if !m.accuracyPass && cfg.ragTopK == 3 {
            return BudgetTestVerdict(passed: false, headline: "过度裁剪 RAG（Top-3）导致准确度跌至 \(m.accuracyPercent)%",
                                     detail: "虽然 Token 水位很低，但召回文档过少导致关键政策条款缺失，模型开始猜答案。",
                                     takeaway: "优先清理冗余 Schema 与历史噪音，再选均衡 Top-8 守住召回底线。")
        }
        if !cfg.lazyMcpTools {
            return BudgetTestVerdict(passed: false, headline: "15 个 MCP 工具全量注入撑爆上下文（\(m.tokens) Tokens）",
                                     detail: "全量注入工具 Schema 既浪费数千 Token，又会分散模型注意力、降低工具选择准确度。",
                                     takeaway: "采用按需延迟加载 MCP 工具（Progressive Disclosure），只在需要时展开目标定义。")
        }
        return BudgetTestVerdict(passed: false, headline: "上下文仍超预算（\(m.tokens) / \(maxTokens) Tokens）",
                                 detail: "美化缩进 JSON、未压缩多轮历史或过高 Top-15 仍在吞噬窗口与账单。",
                                 takeaway: "同时启用历史摘要、紧凑 JSON 并将 RAG 调回 Top-8，即可兼顾预算与准确度。")
    }

    static let rounds: [ContextBudgetRound] = [
        ContextBudgetRound(
            id: "r1", title: "8K 客服窗口防爆仓",
            brief: "18 轮客服对话加上全量知识片段把 8,000 Token 窗口挤爆了！请在不跌破 85% 准确度的前提下把水位压回 8K、单次费用控在 $0.050 以内。",
            systemPromptToggleTitle: "System Prompt 放头部（固定前缀）",
            maxTokens: 8_000, maxCostUSD: 0.050, minAccuracy: 85, baseTokens: 1_000, baseAccuracy: 83,
            fullMcpTokens: 2_600, lazyMcpTokens: 450, fullMcpAccDelta: 0, lazyMcpAccDelta: 2,
            prettyJsonTokens: 1_400, compactJsonTokens: 700, fullHistoryTokens: 3_500, summaryHistoryTokens: 1_100,
            ratePer1KUSD: 0.0075, cacheDiscountFactor: 0.45, maxCacheHitPercent: 78,
            initialConfig: ContextTuningConfig(systemPromptAtHead: true, lazyMcpTools: false, compactJson: false, summarizeHistory: false, ragTopK: 15),
            successTakeaway: "先砍冗余工具 Schema 与历史噪音，再用均衡 RAG Top-8 守住召回底线。"
        ),
        ContextBudgetRound(
            id: "r2", title: "MCP 15 工具 Schema 瘦身 + 压缩 JSON",
            brief: "研发 Agent 挂载了 15 个 MCP 工具与美化 JSON 返回体，既超 6K 预算又诱发模型选错工具。请把工具与载荷瘦身，并将准确度拉到 88% 以上。",
            systemPromptToggleTitle: "System Prompt 放头部（固定前缀）",
            maxTokens: 6_000, maxCostUSD: 0.036, minAccuracy: 88, baseTokens: 900, baseAccuracy: 80,
            fullMcpTokens: 3_700, lazyMcpTokens: 550, fullMcpAccDelta: -5, lazyMcpAccDelta: 5,
            prettyJsonTokens: 1_800, compactJsonTokens: 650, fullHistoryTokens: 2_400, summaryHistoryTokens: 950,
            ratePer1KUSD: 0.0085, cacheDiscountFactor: 0.45, maxCacheHitPercent: 82,
            initialConfig: ContextTuningConfig(systemPromptAtHead: true, lazyMcpTools: false, compactJson: false, summarizeHistory: true, ragTopK: 8),
            successTakeaway: "MCP 按需加载不仅省下 80%+ 工具 Token，还能消除工具混淆、反升准确率。"
        ),
        ContextBudgetRound(
            id: "r3", title: "KV-Cache 前缀命中省 75% 账单",
            brief: "高频代码审查 Agent 把动态时间戳拼在了 System Prompt 开头，导致 KV-Cache 命中率归零、单次费用超标！请修复前缀缓存并将账单压到 $0.025 以内。",
            systemPromptToggleTitle: "固定 System 放头部（移除开头动态时间戳）",
            maxTokens: 7_000, maxCostUSD: 0.025, minAccuracy: 88, baseTokens: 1_100, baseAccuracy: 82,
            fullMcpTokens: 2_800, lazyMcpTokens: 500, fullMcpAccDelta: -2, lazyMcpAccDelta: 3,
            prettyJsonTokens: 1_500, compactJsonTokens: 650, fullHistoryTokens: 2_600, summaryHistoryTokens: 1_000,
            ratePer1KUSD: 0.0095, cacheDiscountFactor: 0.75, maxCacheHitPercent: 92,
            initialConfig: ContextTuningConfig(systemPromptAtHead: false, lazyMcpTools: true, compactJson: false, summarizeHistory: true, ragTopK: 8),
            successTakeaway: "保持 Prompt 前缀严格静态不变，可让 KV-Cache 命中率突破 90%，账单直降 ~75%。"
        )
    ]
}
