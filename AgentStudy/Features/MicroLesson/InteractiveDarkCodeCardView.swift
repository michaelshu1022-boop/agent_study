import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Dedicated dark syntax-highlighted interactive code card with one-tap copy
/// and an expandable simulated terminal output preview pane.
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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @State private var isOutputExpanded = false
    @State private var hasCopied = false
    @State private var copyResetTask: Task<Void, Never>?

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
        .sensoryFeedback(.selection, trigger: isOutputExpanded)
        .sensoryFeedback(.success, trigger: hasCopied) { _, newValue in newValue }
        .onDisappear {
            copyResetTask?.cancel()
            copyResetTask = nil
        }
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
        .background(DarkPalette.headerSurface)
    }

    private var titleAndLanguageGroup: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            languagePill

            Text(example.title)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(DarkPalette.titleInk)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var languagePill: some View {
        let pillShape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return Text(example.language.uppercased())
            .font(SharedTypography.protocolBadge)
            .foregroundStyle(accentColor)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background { pillShape.fill(accentColor.opacity(0.16)) }
            .overlay { pillShape.strokeBorder(accentColor.opacity(0.35), lineWidth: 1) }
    }

    private var actionButtonsRow: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            copyCodeButton
            runPreviewButton
        }
    }

    private var copyCodeButton: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let iconName = hasCopied ? "checkmark" : "doc.on.doc"
        let tintColor = hasCopied ? DarkPalette.terminalGreen : DarkPalette.mutedInk

        return Button {
            performCopyCode()
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: iconName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(tintColor)
                    .accessibilityHidden(true)
                Text(hasCopied ? "已复制" : "复制")
                    .font(SharedTypography.footnote.weight(.medium))
                    .foregroundStyle(hasCopied ? DarkPalette.terminalGreen : DarkPalette.titleInk)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background { pillShape.fill(Color.white.opacity(0.06)) }
            .overlay { pillShape.strokeBorder(DarkPalette.border, lineWidth: 1) }
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(hasCopied ? "代码已复制到剪贴板" : "复制示例代码")
    }

    private var runPreviewButton: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let symbolName = isOutputExpanded ? "chevron.up" : "play.fill"
        let buttonTitle = isOutputExpanded ? "收起输出" : "运行预览"

        return Button {
            toggleRunPreview()
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: symbolName)
                    .font(SharedTypography.footnote.weight(.bold))
                    .foregroundStyle(isOutputExpanded ? DarkPalette.titleInk : Color.white)
                    .accessibilityHidden(true)
                Text(buttonTitle)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isOutputExpanded ? DarkPalette.titleInk : Color.white)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background {
                pillShape.fill(isOutputExpanded ? Color.white.opacity(0.12) : accentColor)
            }
            .overlay {
                pillShape.strokeBorder(
                    isOutputExpanded ? DarkPalette.border : accentColor.opacity(0.6),
                    lineWidth: 1
                )
            }
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(isOutputExpanded ? "收起代码运行输出" : "运行代码并查看模拟输出")
    }

    private var codeBodySection: some View {
        ScrollView(.horizontal) {
            Text(SyntaxHighlightFormatter.highlight(example.code, language: example.language))
                .font(SharedTypography.protocolCode)
                .lineSpacing(5)
                .textSelection(.enabled)
                .padding(SharedDesignTokens.Space.sm16)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.automatic)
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

                Spacer(minLength: 0)
            }

            ScrollView(.horizontal) {
                Text(example.simulatedOutput)
                    .font(SharedTypography.protocolCode)
                    .foregroundStyle(DarkPalette.outputInk)
                    .lineSpacing(4)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DarkPalette.terminalSurface)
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

    private func performCopyCode() {
        #if canImport(UIKit)
        UIPasteboard.general.string = example.code
        #endif

        copyResetTask?.cancel()
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            hasCopied = true
        }
        copyResetTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1600))
            guard !Task.isCancelled else { return }
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                hasCopied = false
            }
        }
    }
}
