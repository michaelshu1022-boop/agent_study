import SwiftUI

/// Single-question-per-step guided framework & Agent paradigm decision wizard (`第 X / 5 步`)
/// leading to one crisp architecture recommendation card and a single Primary CTA.
public struct FrameworkDecisionTreeView: View {
    private let stepIndex: Int
    private let isComplete: Bool
    private let recommendation: FrameworkRecommendation
    private let onAnswerBinary: @MainActor (Bool) -> Void
    private let onAnswerFinalPreference: @MainActor (CareerArenaStore.FinalLoopPreference) -> Void
    private let onStepBack: @MainActor () -> Void
    private let onReset: @MainActor () -> Void
    private let onOpenParadigmLab: @MainActor () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var feedbackPulse = 0

    public init(
        stepIndex: Int,
        isComplete: Bool,
        recommendation: FrameworkRecommendation,
        onAnswerBinary: @escaping @MainActor (Bool) -> Void,
        onAnswerFinalPreference: @escaping @MainActor (CareerArenaStore.FinalLoopPreference) -> Void,
        onStepBack: @escaping @MainActor () -> Void,
        onReset: @escaping @MainActor () -> Void,
        onOpenParadigmLab: @escaping @MainActor () -> Void
    ) {
        self.stepIndex = stepIndex
        self.isComplete = isComplete
        self.recommendation = recommendation
        self.onAnswerBinary = onAnswerBinary
        self.onAnswerFinalPreference = onAnswerFinalPreference
        self.onStepBack = onStepBack
        self.onReset = onReset
        self.onOpenParadigmLab = onOpenParadigmLab
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            if isComplete {
                recommendationCard
                primaryLabCTA
            } else {
                stepProgressHeader
                activeQuestionCard
                stepChoicesStack
            }
        }
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: stepIndex)
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: isComplete)
        .appSensoryFeedback(.selection, trigger: feedbackPulse)
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private var currentPrompt: (kicker: String, question: String, detail: String, yesTitle: String, yesSub: String, noTitle: String, noSub: String) {
        switch stepIndex {
        case 0:
            ("第 1 步 · 确定性边界", "业务控制流是否完全固定、分支可枚举？",
             "例如固定字段表单抽取或明确规则的意图分流，不需要自主循环探索。",
             "是 · 路径固定明确", "优先使用 Router / 确定性工作流，延迟低且稳定",
             "否 · 需要动态推理决策", "进入下一步，确认人机控制权分配")
        case 1:
            ("第 2 步 · 控制权分配", "是否需要人工与 Agent 实时共享编辑状态并即时确认？",
             "例如 IDE 行内补全、文档协同润色，对响应延迟敏感且由人工保留最终确认权。",
             "是 · 人机协同确认", "选择 Copilot 协同模式，使用版本号防止状态覆盖",
             "否 · 允许异步或自主执行", "进入下一步，确认持久化暂停需求")
        case 2:
            ("第 3 步 · 持久化审批", "是否需要跨小时或跨天的任务暂停恢复与状态审计？",
             "例如财务报销人工审批、服务重启后按 thread_id 无重放续跑。",
             "是 · 需要持久化状态图", "选择 LangGraph v1.x StateGraph + PostgresSaver",
             "否 · 无需跨天检查点", "进入下一步，确认多角色协作方式")
        case 3:
            ("第 4 步 · 去中心化接力", "是否需要多个专业角色按上下文动态转交任务？",
             "例如开放式客服分流、无需中心调度器的轻量角色接力。",
             "是 · 按需动态接力", "选择 Swarm 模式，配置 max_hops 与摘要防死循环",
             "否 · 单核循环或中心编排", "进入最后一步，确认推理与成本偏好")
        default:
            ("第 5 步 · 内核与成本偏好", "核心循环最看重推理缓存优化、轻量低 Token 还是后台异步交付？",
             "选择最贴合团队约束的方案，可随时返回上一步调整。", "", "", "", "")
        }
    }

    private var stepProgressHeader: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            SemanticStatusBadgeView(
                label: "第 \(min(stepIndex + 1, CareerArenaStore.totalDecisionSteps)) / \(CareerArenaStore.totalDecisionSteps) 步",
                tone: .neutral,
                systemImage: "arrow.triangle.branch"
            )
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            if stepIndex > 0 {
                Button {
                    feedbackPulse += 1
                    onStepBack()
                } label: {
                    Label("上一步", systemImage: "chevron.left")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                        .background(
                            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
                                .fill(SharedDesignTokens.surfaceInset)
                        )
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
    }

    private var activeQuestionCard: some View {
        let prompt = currentPrompt
        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Text(prompt.kicker)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)

                Text(prompt.question)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(prompt.detail)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var stepChoicesStack: some View {
        if stepIndex < 4 {
            let prompt = currentPrompt
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                decisionChoiceCard(
                    title: prompt.yesTitle,
                    subtitle: prompt.yesSub,
                    symbolName: "checkmark.circle.fill",
                    symbolTint: SharedDesignTokens.statusVerified
                ) {
                    feedbackPulse += 1
                    onAnswerBinary(true)
                }
                decisionChoiceCard(
                    title: prompt.noTitle,
                    subtitle: prompt.noSub,
                    symbolName: "arrow.right.circle.fill",
                    symbolTint: SharedDesignTokens.accentTerracotta
                ) {
                    feedbackPulse += 1
                    onAnswerBinary(false)
                }
            }
        } else {
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                decisionChoiceCard(
                    title: "深度推理多步工具（DeepSeek 适配）",
                    subtitle: "全轮次 reasoning_content 续传、硬盘前缀缓存与 DSML 容错",
                    symbolName: "cpu.fill",
                    symbolTint: SharedDesignTokens.accentTerracotta
                ) {
                    feedbackPulse += 1
                    onAnswerFinalPreference(.reasoningTools)
                }
                decisionChoiceCard(
                    title: "轻量低 Token 易于定制（PiAgent / 原生循环）",
                    subtitle: "少于 1,000 Token 系统提示词，轻量四工具内核无多余抽象",
                    symbolName: "wrench.and.screwdriver.fill",
                    symbolTint: SharedDesignTokens.statusVerified
                ) {
                    feedbackPulse += 1
                    onAnswerFinalPreference(.minimalTokens)
                }
                decisionChoiceCard(
                    title: "后台异步长程交付（Autopilot / Orchestrator-Worker）",
                    subtitle: "主控规划、子任务沙箱隔离执行与自动化验证门禁",
                    symbolName: "person.3.sequence.fill",
                    symbolTint: SharedDesignTokens.statusWarning
                ) {
                    feedbackPulse += 1
                    onAnswerFinalPreference(.backgroundAutopilot)
                }
            }
        }
    }

    private func decisionChoiceCard(
        title: String,
        subtitle: String,
        symbolName: String,
        symbolTint: Color,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        Button(action: action) {
            CraftSurfaceCardView {
                HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                    Image(systemName: symbolName)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(symbolTint)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text(title)
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(subtitle)
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: SharedDesignTokens.Space.xxs4)
                    Image(systemName: "chevron.right")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var recommendationCard: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                let badge = SemanticStatusBadgeView(
                    label: recommendation.paradigmTag,
                    tone: .verified,
                    systemImage: "checkmark.seal.fill"
                )
                let resetButton = Button("重新选择") {
                    feedbackPulse += 1
                    onReset()
                }
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(minHeight: SharedDesignTokens.minimumTapTarget)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        badge
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        resetButton
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        badge
                        resetButton
                    }
                }

                Text(recommendation.primaryStack)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(recommendation.whyChoose)
                    .font(SharedTypography.body)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                CraftSurfaceCardView(isInset: true) {
                    HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(SharedTypography.subheadline)
                            .foregroundStyle(SharedDesignTokens.statusWarning)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                            Text("注意事项")
                                .font(SharedTypography.protocolBadge)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                            Text(recommendation.tradeoffWarning)
                                .font(SharedTypography.footnote)
                                .foregroundStyle(SharedDesignTokens.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                Text("关联课程：第 \(recommendation.linkedChapterCode) 课 · 知识卡 #\(recommendation.linkedVaultCardNumber < 10 ? "0" : "")\(recommendation.linkedVaultCardNumber)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
        }
    }

    private var primaryLabCTA: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        return Button {
            feedbackPulse += 1
            onOpenParadigmLab()
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "flask.fill")
                    .font(SharedTypography.cardTitle)
                    .accessibilityHidden(true)
                Text("前往架构范式练习")
                    .font(SharedTypography.cardTitle)
            }
            .foregroundStyle(onTerracottaForeground)
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(shape.fill(SharedDesignTokens.accentTerracotta))
        }
        .buttonStyle(TactilePressButtonStyle())
    }
}
