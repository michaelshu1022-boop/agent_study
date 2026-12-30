import SwiftUI

/// Atmospheric Fog-of-War veil rendered over locked future units on the S-curve learning map.
/// Blends seamlessly into `CanvasPrimary` with zero outer box borders and degrades cleanly for
/// `accessibilityReduceTransparency` and `accessibilityReduceMotion`.
internal struct FogOfWarOverlayView: View {
    private let pillar: PillarID
    private let prerequisitePillar: PillarID?
    private let onStartSkipExam: @MainActor () -> Void
    private let onPreviewGuidebook: @MainActor () -> Void

    @State private var mistPulseActive = false

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorScheme) private var colorScheme

    internal init(
        pillar: PillarID,
        prerequisitePillar: PillarID?,
        onStartSkipExam: @escaping @MainActor () -> Void,
        onPreviewGuidebook: @escaping @MainActor () -> Void
    ) {
        self.pillar = pillar
        self.prerequisitePillar = prerequisitePillar
        self.onStartSkipExam = onStartSkipExam
        self.onPreviewGuidebook = onPreviewGuidebook
    }

    internal var body: some View {
        ZStack(alignment: .top) {
            mistVeilLayer
                .allowsHitTesting(false)

            unlockPromptCard
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
                .padding(.top, SharedDesignTokens.Space.lg32)
                .padding(.bottom, SharedDesignTokens.Space.md24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            syncMistPulseAnimation()
        }
        .onChange(of: reduceMotion) { _, _ in
            syncMistPulseAnimation()
        }
        .onChange(of: reduceTransparency) { _, _ in
            syncMistPulseAnimation()
        }
    }

    private func syncMistPulseAnimation() {
        if reduceMotion || reduceTransparency {
            withAnimation(nil) {
                mistPulseActive = false
            }
        } else if !mistPulseActive {
            withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true)) {
                mistPulseActive = true
            }
        }
    }

    @ViewBuilder
    private var mistVeilLayer: some View {
        if reduceTransparency {
            SharedDesignTokens.canvasPrimary
                .opacity(0.92)
                .accessibilityHidden(true)
        } else {
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .mask(edgeFeatherMask)

                LinearGradient(
                    stops: [
                        .init(
                            color: SharedDesignTokens.canvasPrimary.opacity(mistPulseActive ? 0.72 : 0.66),
                            location: 0.0
                        ),
                        .init(
                            color: SharedDesignTokens.canvasPrimary.opacity(mistPulseActive ? 0.88 : 0.84),
                            location: 0.48
                        ),
                        .init(
                            color: SharedDesignTokens.canvasPrimary.opacity(0.94),
                            location: 1.0
                        )
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .accessibilityHidden(true)
        }
    }

    private var edgeFeatherMask: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.0),
                .init(color: .white, location: 0.08),
                .init(color: .white, location: 0.90),
                .init(color: .clear, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var unlockPromptCard: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: pillar)
        let adaptiveAccent = unitPalette.readableForeground(for: colorScheme)
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let strokeWidth: CGFloat = differentiateWithoutColor ? 2 : 1.5

        return VStack(spacing: SharedDesignTokens.Space.compact12) {
            SemanticStatusBadgeView(
                label: "已锁定 · 未探索区域",
                tone: .neutral,
                systemImage: "lock.fill"
            )

            Text("\(pillar.learningUnitLabel) · \(pillar.shortTitle)")
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(prerequisiteHintText)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            skipExamPrimaryButton(unitPalette: unitPalette)
                .padding(.top, SharedDesignTokens.Space.xxs4)

            Button(action: onPreviewGuidebook) {
                Label("预览单元大纲", systemImage: "book.closed")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(adaptiveAccent)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityHint("轻点查看本单元的 8 节课程目录")
        }
        .padding(SharedDesignTokens.Space.md24)
        .frame(maxWidth: 360)
        .background { cardShape.fill(SharedDesignTokens.surfaceCard) }
        .overlay { cardShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: strokeWidth) }
        .shadow(
            color: SharedDesignTokens.elevationShadow(for: colorScheme, lightOpacity: 0.08, darkOpacity: 0.34),
            radius: 16,
            x: 0,
            y: 6
        )
    }

    private func skipExamPrimaryButton(unitPalette: PathUnitVisualPalette) -> some View {
        let buttonShape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        return Button(action: onStartSkipExam) {
            Label("跳级测验", systemImage: "bolt.shield.fill")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background {
                    ZStack {
                        buttonShape
                            .fill(unitPalette.lip)
                            .offset(y: 4)
                        buttonShape
                            .fill(unitPalette.face)
                    }
                }
                .padding(.bottom, 4)
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
        .accessibilityLabel("参加\(pillar.learningUnitLabel)跳级测验")
        .accessibilityHint("通过本单元跳级测验即可标记通过并解锁下一单元，本单元课程随时可回看")
    }

    private var prerequisiteHintText: String {
        if let prerequisitePillar {
            return "完成「\(prerequisitePillar.learningUnitLabel) · \(prerequisitePillar.shortTitle)」即可自动解锁；通过本单元跳级测验即可标记通过并解锁下一单元，本单元课程随时可回看。"
        }
        return "通过本单元跳级测验即可标记通过并解锁下一单元，本单元课程随时可回看。"
    }
}
