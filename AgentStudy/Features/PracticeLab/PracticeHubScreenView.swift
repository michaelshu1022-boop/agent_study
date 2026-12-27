import SwiftUI

/// Unified `练习` hub seamlessly switching between spaced-repetition Flashcard Review (`闪卡复习`),
/// Interactive Protocol & Architecture Labs (`互动实验`), and unrestricted Free Playground (`自由实验`)
/// on a borderless full-bleed canvas.
public struct PracticeHubScreenView: View {
    @Environment(AppStateStore.self) private var environmentAppState: AppStateStore?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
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

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: SharedDesignTokens.Space.xxs4) {
                    segmentButtons(appState: appState, accent: accent)
                }
            } else {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    segmentButtons(appState: appState, accent: accent)
                }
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

    @ViewBuilder
    private func segmentButtons(appState: AppStateStore, accent: Color) -> some View {
        ForEach(PracticeHubSegment.allCases) { segment in
            segmentButton(
                segment: segment,
                isSelected: appState.selectedPracticeSegment == segment,
                accent: accent,
                appState: appState
            )
        }
    }

    private func segmentButton(
        segment: PracticeHubSegment,
        isSelected: Bool,
        accent: Color,
        appState: AppStateStore
    ) -> some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let title = segment.displayTitle
        let symbol = segment.symbolName

        return Button {
            selectSegment(segment, appState: appState)
        } label: {
            segmentLabelContent(title: title, symbol: symbol, isSelected: isSelected, accent: accent)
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
    private func segmentLabelContent(
        title: String,
        symbol: String,
        isSelected: Bool,
        accent: Color
    ) -> some View {
        let titleFont = Font.system(.subheadline, design: .rounded).weight(isSelected ? .bold : .medium)
        let titleColor = isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary

        if dynamicTypeSize.isAccessibilitySize {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: symbol)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)

                Text(title)
                    .font(titleFont)
                    .foregroundStyle(titleColor)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: symbol)
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary)
                        .accessibilityHidden(true)

                    Text(title)
                        .font(titleFont)
                        .foregroundStyle(titleColor)
                        .lineLimit(1)
                }

                Text(title)
                    .font(titleFont)
                    .foregroundStyle(titleColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xxs4)
        }
    }

    @ViewBuilder
    private func activeSegmentContent(appState: AppStateStore) -> some View {
        switch appState.selectedPracticeSegment {
        case .flashcardReview:
            ReviewDeskScreenView(
                appState: appState,
                isEmbeddedInPracticeHub: true,
                onLaunchFaultDrill: {
                    appState.requestPracticeLab("incidentReplayDesk", pillar: .productionEngineering)
                },
                onOpenCareerArena: {
                    appState.push(.careerArena, on: .practiceLab)
                }
            )
        case .interactiveLabs:
            PracticeArenaHostView(appState: appState, isEmbeddedInPracticeHub: true)
        case .playground:
            LearningPlaygroundView(appState: appState, isEmbeddedInPracticeHub: true)
        }
    }

    private func selectSegment(_ segment: PracticeHubSegment, appState: AppStateStore) {
        guard appState.selectedPracticeSegment != segment else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            appState.selectedPracticeSegment = segment
        }
    }
}
