import SwiftUI

/// Dedicated dark syntax-highlighted interactive code card with soft-wrap/horizontal-scroll
/// toggle, line-number gutter, and an expandable simulated terminal output preview pane.
public struct InteractiveDarkCodeCardView: View {
    private enum DarkPalette {
        static let surface = Color(red: 0.078, green: 0.098, blue: 0.137)
        static let headerSurface = Color(red: 0.106, green: 0.129, blue: 0.176)
        static let terminalSurface = Color(red: 0.055, green: 0.071, blue: 0.102)
        static let border = Color(red: 0.165, green: 0.196, blue: 0.255)
        static let titleInk = Color(red: 0.918, green: 0.941, blue: 0.976)
        static let mutedInk = Color(red: 0.580, green: 0.639, blue: 0.722)
        static let outputInk = Color(red: 0.820, green: 0.961, blue: 0.875)
        static let terminalGreen = Color(red: 0.290, green: 0.871, blue: 0.502)
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var gutterWidth: CGFloat = 24
    @State private var isOutputExpanded = false
    @State private var isSoftWrapEnabled = true

    private let example: CodeExampleBlock
    private let accentColor: Color
    private let onRunPreview: (@MainActor () -> Void)?

    public init(
        example: CodeExampleBlock,
        accentColor: Color,
        onRunPreview: (@MainActor () -> Void)? = nil
    ) {
        self.example = example
        self.accentColor = accentColor
        self.onRunPreview = onRunPreview
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let borderWidth: CGFloat = differentiateWithoutColor ? 1.5 : 1

        VStack(alignment: .leading, spacing: 0) {
            headerBar

            Rectangle()
                .fill(DarkPalette.border)
                .frame(height: 1)

            codeBodySection

            if isOutputExpanded {
                Rectangle()
                    .fill(DarkPalette.border)
                    .frame(height: 1)

                terminalOutputSection
                    .transition(outputTransition)
            }
        }
        .background { shape.fill(DarkPalette.surface) }
        .clipShape(shape)
        .overlay { shape.strokeBorder(DarkPalette.border, lineWidth: borderWidth) }
        .shadow(color: Color.black.opacity(0.14), radius: 12, x: 0, y: 6)
        .appSensoryFeedback(.selection, trigger: isOutputExpanded)
        .appSensoryFeedback(.selection, trigger: isSoftWrapEnabled)
    }

    private var codeLines: [String] {
        example.code
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)
    }

    private var outputTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top))
    }

    private var headerBar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                titleAndLanguageGroup
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                actionButtonsRow
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                titleAndLanguageGroup
                actionButtonsRow
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DarkPalette.headerSurface)
    }

    private var titleAndLanguageGroup: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            languagePill

            Text(example.title)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(DarkPalette.titleInk)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var languagePill: some View {
        let pillShape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return Text(example.language.uppercased())
            .font(SharedTypography.protocolBadge)
            .foregroundStyle(DarkPalette.titleInk)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background { pillShape.fill(accentColor.opacity(0.22)) }
            .overlay { pillShape.strokeBorder(accentColor.opacity(0.55), lineWidth: 1) }
    }

    private var actionButtonsRow: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            wrapModeToggleButton
            runPreviewButton
        }
    }

    private var wrapModeToggleButton: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let iconName = isSoftWrapEnabled ? "text.word.spacing" : "arrow.left.and.right"
        let buttonTitle = isSoftWrapEnabled ? "自动换行" : "横向滚动"
        let tintColor = isSoftWrapEnabled ? DarkPalette.titleInk : DarkPalette.mutedInk
        let fillColor = isSoftWrapEnabled ? accentColor.opacity(0.20) : Color.white.opacity(0.06)
        let strokeColor = isSoftWrapEnabled ? accentColor.opacity(0.52) : DarkPalette.border

        return Button {
            toggleWrapMode()
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: iconName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(tintColor)
                    .accessibilityHidden(true)
                Text(buttonTitle)
                    .font(SharedTypography.footnote.weight(.medium))
                    .foregroundStyle(DarkPalette.titleInk)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background { pillShape.fill(fillColor) }
            .overlay { pillShape.strokeBorder(strokeColor, lineWidth: 1) }
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(isSoftWrapEnabled ? "当前自动换行" : "当前横向滚动")
        .accessibilityHint("轻点切换自动换行或横向滚动代码排版")
    }

    private var runPreviewButton: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let symbolName = isOutputExpanded ? "chevron.up" : "play.fill"
        let buttonTitle = isOutputExpanded ? "收起输出" : "运行预览"
        let activeInk: Color = colorScheme == .dark ? DarkPalette.surface : Color.white
        let labelInk: Color = isOutputExpanded ? DarkPalette.titleInk : activeInk

        return Button {
            toggleRunPreview()
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: symbolName)
                    .font(SharedTypography.footnote.weight(.bold))
                    .foregroundStyle(labelInk)
                    .accessibilityHidden(true)
                Text(buttonTitle)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(labelInk)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background {
                if isOutputExpanded {
                    pillShape.fill(Color.white.opacity(0.12))
                } else if colorScheme == .dark {
                    pillShape.fill(accentColor)
                } else {
                    ZStack {
                        pillShape.fill(accentColor)
                        pillShape.fill(Color.black.opacity(0.24))
                    }
                }
            }
            .overlay {
                pillShape.strokeBorder(
                    isOutputExpanded ? DarkPalette.border : accentColor.opacity(0.65),
                    lineWidth: 1
                )
            }
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(isOutputExpanded ? "收起代码运行输出" : "运行代码并查看模拟输出")
    }

    @ViewBuilder
    private var codeBodySection: some View {
        if isSoftWrapEnabled {
            wrappedCodeSection
        } else {
            horizontalScrollCodeSection
        }
    }

    private var wrappedCodeSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(codeLines.enumerated()), id: \.offset) { index, line in
                codeLineRow(number: index + 1, line: line, isSoftWrap: true)
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var horizontalScrollCodeSection: some View {
        ScrollView(.horizontal) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(codeLines.enumerated()), id: \.offset) { index, line in
                    codeLineRow(number: index + 1, line: line, isSoftWrap: false)
                }
            }
            .padding(.leading, SharedDesignTokens.Space.compact12)
            .padding(.trailing, SharedDesignTokens.Space.md24)
            .padding(.vertical, SharedDesignTokens.Space.sm16)
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)
        .overlay(alignment: .trailing) {
            trailingFadeCue(surfaceColor: DarkPalette.surface)
        }
    }

    private func codeLineRow(number: Int, line: String, isSoftWrap: Bool) -> some View {
        HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            Text(String(format: "%02d", number))
                .font(SharedTypography.codeBlock)
                .monospacedDigit()
                .foregroundStyle(DarkPalette.mutedInk.opacity(0.65))
                .frame(width: gutterWidth, alignment: .trailing)
                .padding(.vertical, 2.5)
                .accessibilityHidden(true)

            Rectangle()
                .fill(DarkPalette.border.opacity(0.6))
                .frame(width: 1)
                .accessibilityHidden(true)

            highlightedCodeText(line, isSoftWrap: isSoftWrap)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func highlightedCodeText(_ line: String, isSoftWrap: Bool) -> some View {
        let displayLine = line.isEmpty ? " " : line
        let highlighted = SyntaxHighlightFormatter.highlight(displayLine, language: example.language)

        if isSoftWrap {
            Text(highlighted)
                .font(SharedTypography.codeBlock)
                .lineSpacing(5)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 2.5)
        } else {
            Text(highlighted)
                .font(SharedTypography.codeBlock)
                .lineSpacing(5)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.vertical, 2.5)
        }
    }

    private func trailingFadeCue(surfaceColor: Color) -> some View {
        LinearGradient(
            colors: [.clear, surfaceColor],
            startPoint: .leading,
            endPoint: .trailing
        )
        .frame(width: 18)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var terminalOutputSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text("$ run")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(DarkPalette.terminalGreen)

                Text(example.outputLabel)
                    .font(SharedTypography.footnote.weight(.medium))
                    .foregroundStyle(DarkPalette.mutedInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }

            terminalOutputBody
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DarkPalette.terminalSurface)
    }

    @ViewBuilder
    private var terminalOutputBody: some View {
        if isSoftWrapEnabled {
            Text(example.simulatedOutput)
                .font(SharedTypography.codeBlock)
                .foregroundStyle(DarkPalette.outputInk)
                .lineSpacing(5)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, SharedDesignTokens.Space.xxs4)
        } else {
            ScrollView(.horizontal) {
                Text(example.simulatedOutput)
                    .font(SharedTypography.codeBlock)
                    .foregroundStyle(DarkPalette.outputInk)
                    .lineSpacing(5)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.leading, SharedDesignTokens.Space.xxs4)
                    .padding(.trailing, SharedDesignTokens.Space.md24)
                    .padding(.bottom, SharedDesignTokens.Space.xxs4)
            }
            .scrollIndicators(.visible)
            .overlay(alignment: .trailing) {
                trailingFadeCue(surfaceColor: DarkPalette.terminalSurface)
            }
        }
    }

    private func toggleWrapMode() {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            isSoftWrapEnabled.toggle()
        }
    }

    private func toggleRunPreview() {
        let willExpand = !isOutputExpanded
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            isOutputExpanded = willExpand
        }
        if willExpand {
            onRunPreview?()
        }
    }
}
