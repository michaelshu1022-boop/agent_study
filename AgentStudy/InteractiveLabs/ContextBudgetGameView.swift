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
        .appSensoryFeedback(.selection, trigger: selectionHapticCount)
        .appSensoryFeedback(.success, trigger: successHapticCount)
        .appSensoryFeedback(.warning, trigger: warningHapticCount)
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
        let caption = value == 3 ? "精简召回" : (value == 8 ? "中档召回" : "宽口径召回")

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
    let id, title, brief, systemPromptToggleTitle, successTakeaway: String
    let maxTokens, minAccuracy, baseTokens, baseAccuracy: Int
    let fullMcpTokens, lazyMcpTokens, fullMcpAccDelta, lazyMcpAccDelta: Int
    let prettyJsonTokens, compactJsonTokens, fullHistoryTokens, summaryHistoryTokens: Int
    let summarizeHistoryAccDelta, top3AccDelta, top8AccDelta, maxCacheHitPercent: Int
    let maxCostUSD, ratePer1KUSD, cacheDiscountFactor: Double
    let initialConfig: ContextTuningConfig

    func evaluate(_ cfg: ContextTuningConfig) -> BudgetMetrics {
        let totalTokens = baseTokens + (cfg.systemPromptAtHead ? 0 : 250) + (cfg.lazyMcpTools ? lazyMcpTokens : fullMcpTokens)
            + (cfg.compactJson ? compactJsonTokens : prettyJsonTokens) + (cfg.summarizeHistory ? summaryHistoryTokens : fullHistoryTokens)
            + (cfg.ragTopK == 3 ? 1_000 : (cfg.ragTopK == 8 ? 2_000 : 3_900))
        let accuracy = min(99, max(55, baseAccuracy + (cfg.systemPromptAtHead ? 2 : -3) + (cfg.lazyMcpTools ? lazyMcpAccDelta : fullMcpAccDelta)
            + (cfg.summarizeHistory ? summarizeHistoryAccDelta : 1) + (cfg.ragTopK == 3 ? top3AccDelta : (cfg.ragTopK == 8 ? top8AccDelta : -1))))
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
        if !m.accuracyPass && cfg.summarizeHistory && summarizeHistoryAccDelta < 0 {
            return BudgetTestVerdict(passed: false, headline: "历史摘要丢失原句细节，准确度跌至 \(m.accuracyPercent)%",
                                     detail: "合规逐条核对依赖原始对话条款，强行压缩历史会丢失关键限定词导致准确度低于 \(minAccuracy)%。",
                                     takeaway: "涉及合同与合规原句核对时应关闭历史摘要，改靠固定前缀缓存与紧凑 JSON 控成本。")
        }
        if !m.accuracyPass && cfg.ragTopK == 3 {
            return BudgetTestVerdict(passed: false, headline: "过度裁剪 RAG（Top-3）导致准确度跌至 \(m.accuracyPercent)%",
                                     detail: "虽然 Token 水位很低，但召回文档过少导致关键政策条款缺失，模型开始猜答案。",
                                     takeaway: "优先清理冗余 Schema 与历史噪音，再提高 RAG 召回档位守住准确度底线。")
        }
        if !cfg.lazyMcpTools {
            return BudgetTestVerdict(passed: false, headline: "15 个 MCP 工具全量注入撑爆上下文（\(m.tokens) Tokens）",
                                     detail: "全量注入工具 Schema 既浪费数千 Token，又会分散模型注意力、降低工具选择准确度。",
                                     takeaway: "采用按需延迟加载 MCP 工具（Progressive Disclosure），只在需要时展开目标定义。")
        }
        return BudgetTestVerdict(passed: false, headline: "当前组合未达标（\(m.tokens) / \(maxTokens) Tokens · \(String(format: "$%.3f", m.costUSD))）",
                                 detail: "请结合本关窗口、费用与准确度红线，重新权衡 Top-K 召回、紧凑 JSON 与历史摘要开关。",
                                 takeaway: "不同业务场景不存在万能配置，需按预算与保真要求动态取舍上下文策略。")
    }

    static let rounds: [ContextBudgetRound] = [
        ContextBudgetRound(
            id: "r1", title: "8K 客服窗口防爆仓",
            brief: "18 轮客服对话加上全量知识片段把 8,000 Token 窗口挤爆了！请在不跌破 88% 准确度的前提下把水位压回 8K、单次费用控在 $0.035 以内。",
            systemPromptToggleTitle: "System Prompt 放头部（固定前缀）",
            successTakeaway: "先砍冗余工具 Schema 与长历史噪音，再用中档 RAG 召回守住政策条款覆盖。",
            maxTokens: 8_000, minAccuracy: 88, baseTokens: 1_000, baseAccuracy: 83,
            fullMcpTokens: 3_600, lazyMcpTokens: 450, fullMcpAccDelta: 0, lazyMcpAccDelta: 2,
            prettyJsonTokens: 1_400, compactJsonTokens: 700, fullHistoryTokens: 4_500, summaryHistoryTokens: 1_100,
            summarizeHistoryAccDelta: 0, top3AccDelta: -6, top8AccDelta: 5, maxCacheHitPercent: 78,
            maxCostUSD: 0.035, ratePer1KUSD: 0.0075, cacheDiscountFactor: 0.45,
            initialConfig: ContextTuningConfig(systemPromptAtHead: true, lazyMcpTools: false, compactJson: false, summarizeHistory: false, ragTopK: 15)
        ),
        ContextBudgetRound(
            id: "r2", title: "极致低预算高频 FAQ",
            brief: "高频单意图 FAQ 机器人预算收紧至 3,800 Token、单次不超过 $0.018，同时保持 ≥88% 准确度。请收窄召回档位并压缩载荷。",
            systemPromptToggleTitle: "System Prompt 放头部（固定前缀）",
            successTakeaway: "单意图高频问答只需 Top-3 精准召回，叠加按需工具与紧凑 JSON 才能压进极低单次预算。",
            maxTokens: 3_800, minAccuracy: 88, baseTokens: 700, baseAccuracy: 80,
            fullMcpTokens: 2_400, lazyMcpTokens: 400, fullMcpAccDelta: -4, lazyMcpAccDelta: 4,
            prettyJsonTokens: 1_450, compactJsonTokens: 500, fullHistoryTokens: 2_200, summaryHistoryTokens: 850,
            summarizeHistoryAccDelta: 0, top3AccDelta: 3, top8AccDelta: 4, maxCacheHitPercent: 82,
            maxCostUSD: 0.018, ratePer1KUSD: 0.0080, cacheDiscountFactor: 0.45,
            initialConfig: ContextTuningConfig(systemPromptAtHead: true, lazyMcpTools: false, compactJson: false, summarizeHistory: true, ragTopK: 8)
        ),
        ContextBudgetRound(
            id: "r3", title: "合规原句逐条核对",
            brief: "法务合同逐条核对 Agent 要求 ≥90% 准确度且单次费用 ≤$0.024（7,200 Token 内）；摘要压缩会抹掉关键免责措辞，请权衡保真与 KV-Cache 省费。",
            systemPromptToggleTitle: "固定 System 放头部（移除开头动态时间戳）",
            successTakeaway: "高精度合规场景应关闭历史摘要保留原句，改靠固定静态前缀实现 92% KV-Cache 命中降本。",
            maxTokens: 7_200, minAccuracy: 90, baseTokens: 1_000, baseAccuracy: 81,
            fullMcpTokens: 2_800, lazyMcpTokens: 500, fullMcpAccDelta: -2, lazyMcpAccDelta: 3,
            prettyJsonTokens: 1_500, compactJsonTokens: 650, fullHistoryTokens: 2_600, summaryHistoryTokens: 1_000,
            summarizeHistoryAccDelta: -7, top3AccDelta: -6, top8AccDelta: 4, maxCacheHitPercent: 92,
            maxCostUSD: 0.024, ratePer1KUSD: 0.0095, cacheDiscountFactor: 0.75,
            initialConfig: ContextTuningConfig(systemPromptAtHead: false, lazyMcpTools: true, compactJson: false, summarizeHistory: true, ragTopK: 8)
        )
    ]
}
