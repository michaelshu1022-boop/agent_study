import SwiftUI

/// Unified `练习` hub seamlessly switching between spaced-repetition Flashcard Review (`闪卡复习`)
/// and Interactive Protocol & Architecture Labs (`互动实验`) on a borderless full-bleed canvas.
public struct PracticeHubScreenView: View {
    @Environment(AppStateStore.self) private var environmentAppState: AppStateStore?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Namespace private var segmentNamespace

    private let injectedAppState: AppStateStore?

    public init(appState: AppStateStore? = nil) {
        self.injectedAppState = appState
    }

    private var resolvedAppState: AppStateStore? {
        injectedAppState ?? environmentAppState
    }

    public var body: some View {
        if let appState = resolvedAppState {
            hubScaffold(appState: appState)
        } else {
            Color.clear
        }
    }

    private func hubScaffold(appState: AppStateStore) -> some View {
        ArcSpaceFrameView(activePillar: appState.activePillar) {
            VStack(spacing: 0) {
                segmentHeaderBar(appState: appState)
                activeSegmentContent(appState: appState)
            }
        }
        .adaptiveNavigationBarHidden()
        .sensoryFeedback(.selection, trigger: appState.selectedPracticeSegment)
        .task {
            await appState.loadInitialDataIfNeeded()
        }
    }

    private func segmentHeaderBar(appState: AppStateStore) -> some View {
        let trackShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar)
            .readableForeground(for: colorScheme)

        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            ForEach(PracticeHubSegment.allCases) { segment in
                segmentButton(
                    segment: segment,
                    isSelected: appState.selectedPracticeSegment == segment,
                    accent: accent,
                    appState: appState
                )
            }
        }
        .padding(SharedDesignTokens.Space.xxs4)
        .background { trackShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        .frame(maxWidth: horizontalSizeClass == .regular ? 720 : .infinity)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, SharedDesignTokens.Space.sm16)
        .padding(.top, SharedDesignTokens.Space.xs8)
        .padding(.bottom, SharedDesignTokens.Space.xs8)
        .background(SharedDesignTokens.canvasPrimary)
    }

    private func segmentButton(
        segment: PracticeHubSegment,
        isSelected: Bool,
        accent: Color,
        appState: AppStateStore
    ) -> some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let title = segmentTitle(for: segment)
        let symbol = segmentSymbolName(for: segment)

        return Button {
            selectSegment(segment, appState: appState)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: symbol)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)

                Text(title)
                    .font(.system(.subheadline, design: .rounded).weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
            .background {
                if isSelected {
                    let pill = pillShape
                        .fill(SharedDesignTokens.surfaceCard)
                        .overlay {
                            pillShape.strokeBorder(
                                differentiateWithoutColor ? accent : SharedDesignTokens.borderHairline,
                                lineWidth: differentiateWithoutColor ? 1.5 : 1
                            )
                        }
                    if reduceMotion {
                        pill
                    } else {
                        pill.matchedGeometryEffect(id: "practice-hub-segment", in: segmentNamespace)
                    }
                }
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func activeSegmentContent(appState: AppStateStore) -> some View {
        switch appState.selectedPracticeSegment {
        case .flashcardReview:
            ReviewDeskScreenView(
                appState: appState,
                isEmbeddedInPracticeHub: true,
                onLaunchFaultDrill: {
                    appState.requestPracticeLab("incidentReplayDesk", pillar: .careerInterviewArena)
                },
                onOpenCareerArena: {
                    appState.push(.careerArena, on: .practiceLab)
                }
            )
        case .interactiveLabs:
            PracticeArenaHostView(appState: appState, isEmbeddedInPracticeHub: true)
        }
    }

    private func selectSegment(_ segment: PracticeHubSegment, appState: AppStateStore) {
        guard appState.selectedPracticeSegment != segment else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            appState.selectedPracticeSegment = segment
        }
    }

    private func segmentTitle(for segment: PracticeHubSegment) -> String {
        switch segment {
        case .flashcardReview: "闪卡复习"
        case .interactiveLabs: "互动实验"
        }
    }

    private func segmentSymbolName(for segment: PracticeHubSegment) -> String {
        switch segment {
        case .flashcardReview: "rectangle.stack.fill"
        case .interactiveLabs: "wrench.and.screwdriver.fill"
        }
    }
}
