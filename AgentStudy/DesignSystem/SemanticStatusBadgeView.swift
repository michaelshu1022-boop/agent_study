import SwiftUI

/// Ergonomic alias for `SemanticStatusBadgeView.Tone`.
public typealias SemanticStatusTone = SemanticStatusBadgeView.Tone

/// Triple-channel semantic status pill pairing an SF Symbol, unambiguous Chinese label,
/// and calibrated semantic token tint/border while honoring Dynamic Type and
/// `accessibilityDifferentiateWithoutColor`.
public struct SemanticStatusBadgeView: View {
    /// Semantic visual tone backed by `SharedDesignTokens`.
    public enum Tone: Hashable, Sendable {
        case verified
        case warning
        case fault
        case neutral
        case accent(Color)

        public var tintColor: Color {
            switch self {
            case .verified: SharedDesignTokens.statusVerified
            case .warning: SharedDesignTokens.statusWarning
            case .fault: SharedDesignTokens.statusFault
            case .neutral: SharedDesignTokens.inkSecondary
            case .accent(let color): color
            }
        }

        public var defaultSymbolName: String {
            switch self {
            case .verified: "checkmark.seal.fill"
            case .warning: "exclamationmark.triangle.fill"
            case .fault: "xmark.octagon.fill"
            case .neutral: "info.circle.fill"
            case .accent: "sparkles"
            }
        }
    }

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var horizontalPadding: CGFloat = SharedDesignTokens.Space.xs8
    @ScaledMetric(relativeTo: .footnote) private var verticalPadding: CGFloat = SharedDesignTokens.Space.xxs4

    private let label: String
    private let tone: Tone
    private let systemImage: String?
    private let accessibilityLabelText: String?

    public init(
        label: String,
        tone: Tone,
        systemImage: String? = nil,
        accessibilityLabel: String? = nil
    ) {
        self.label = label
        self.tone = tone
        self.systemImage = systemImage
        self.accessibilityLabelText = accessibilityLabel
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let tint = tone.tintColor
        let symbolName = systemImage ?? tone.defaultSymbolName
        let borderColor = badgeBorderColor(for: tint)
        let borderWidth: CGFloat = differentiateWithoutColor ? 1.5 : 1

        HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: symbolName)
                .font(SharedTypography.footnote)
                .foregroundStyle(tint)
                .accessibilityHidden(true)

            Text(label)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, verticalPadding)
        .background {
            badgeBackground(shape: shape, tint: tint)
        }
        .overlay {
            shape.strokeBorder(borderColor, lineWidth: borderWidth)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabelText ?? label)
    }

    @ViewBuilder
    private func badgeBackground(shape: RoundedRectangle, tint: Color) -> some View {
        if tone == .neutral {
            shape.fill(SharedDesignTokens.surfaceInset)
        } else {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceCard)
                shape.fill(tint.opacity(differentiateWithoutColor ? 0.10 : 0.08))
            }
        }
    }

    private func badgeBorderColor(for tint: Color) -> Color {
        if tone == .neutral {
            differentiateWithoutColor
                ? SharedDesignTokens.inkPrimary.opacity(0.55)
                : SharedDesignTokens.borderHairline
        } else {
            differentiateWithoutColor ? tint : tint.opacity(0.45)
        }
    }
}
