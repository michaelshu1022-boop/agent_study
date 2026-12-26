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
        .sensoryFeedback(.selection, trigger: feedbackPulse)
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private var currentPrompt: (kicker: String, question: String, detail: String, yesTitle: String, yesSub: String, noTitle: String, noSub: String) {
        switch stepIndex {
        case 0:
            ("STEP 1 · 确定性边界", "业务控制流是否 100% 固定、分支完全可枚举？",
             "例如固定字段发票抽取或确定性意图分流，不需要自主循环探索。",
             "是 · 路径固定可写死", "优先走 Router / 确定性 Workflow，省成本且零漂移",
             "否 · 需要动态推理决策", "进入下一步，判断人机控制权归属")
        case 1:
            ("STEP 2 · 人机方向盘", "是否需要人类与 Agent 实时共享编辑态并即时拍板？",
             "例如 IDE 行内补全、文档协同润色，延迟敏感且由人类掌握最终确认权。",
             "是 · 人类握方向盘共驾", "走 Copilot 副驾驶范式，共享状态版本号防覆盖",
             "否 · 允许异步或自主推进", "进入下一步，排查持久化挂起需求")
        case 2:
            ("STEP 3 · 跨天持久化审批", "是否需要跨小时/跨天数据库暂停恢复或时光倒流审计？",
             "例如财务报销人工审批、容器重启后按 thread_id 无重放续跑。",
             "是 · 必须持久化状态图", "走 LangGraph v1.x StateGraph + PostgresSaver",
             "否 · 无需跨天挂起检查点", "进入下一步，判断多专家接力拓扑")
        case 3:
            ("STEP 4 · 去中心化接力", "是否需要多个专精角色按上下文动态 Peer Handoff 接力？",
             "例如开放式客服分诊、免中心调度瓶颈的轻量专家转交。",
             "是 · 轻量蜂群按需接力", "走 Swarm 范式，配 max_hops 与结构化摘要防死环",
             "否 · 单核循环或中控编排", "进入最后一步，确定模型推理与 Token 预算偏好")
        default:
            ("STEP 5 · 内核与成本约束", "核心循环最看重深度推理省账、极简低 Token 还是后台自主编排？",
             "三选一落定最终生产架构栈，可随时返回上一步推演。", "", "", "", "")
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
                    title: "深度推理多步工具（DeepSeek Harness）",
                    subtitle: "全轮次 reasoning_content 续传 + 硬盘前缀缓存 + DSML 修复",
                    symbolName: "cpu.fill",
                    symbolTint: SharedDesignTokens.accentTerracotta
                ) {
                    feedbackPulse += 1
                    onAnswerFinalPreference(.reasoningTools)
                }
                decisionChoiceCard(
                    title: "极简低 Token 可魔改（PiAgent / Raw Loop）",
                    subtitle: "<1,000 Token 提示词起步，4 把手术刀工具零黑盒抽象税",
                    symbolName: "wrench.and.screwdriver.fill",
                    symbolTint: SharedDesignTokens.statusVerified
                ) {
                    feedbackPulse += 1
                    onAnswerFinalPreference(.minimalTokens)
                }
                decisionChoiceCard(
                    title: "异步长程后台交付（Autopilot / Orchestrator-Worker）",
                    subtitle: "总指挥禁写 + 正交 Worker 沙箱施工 + 确定性验收门禁",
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
                let resetButton = Button("重新推演") {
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
                            Text("架构权衡警示")
                                .font(SharedTypography.protocolBadge)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                            Text(recommendation.tradeoffWarning)
                                .font(SharedTypography.footnote)
                                .foregroundStyle(SharedDesignTokens.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                Text("关联微课：第 \(recommendation.linkedChapterCode) 节 · 手账卡 #\(recommendation.linkedVaultCardNumber < 10 ? "0" : "")\(recommendation.linkedVaultCardNumber)")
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
                Text("前往范式演练台实操")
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
