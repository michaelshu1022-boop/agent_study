import SwiftUI

/// Raycast-inspired `⌘K` Command Palette querying the off-main-thread `CurriculumRepository`
/// across all 9 worlds, 63 chapters, and bundled FSRS flashcards.
public struct CommandPaletteSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [CommandSearchResult] = []
    private let appState: AppStateStore

    public init(appState: AppStateStore) {
        self.appState = appState
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                searchInputField
                resultsList
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.top, SharedDesignTokens.Space.sm16)
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle("全局指令面板")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        dismiss()
                    }
                }
            }
            .task(id: query) {
                results = await appState.search(query: query)
            }
        }
    }

    private var searchInputField: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            TextField("输入 MCP、stdout、LangGraph、DeepSeek 或题号…", text: $query)
                .font(SharedTypography.body)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .accessibilityLabel("清空搜索关键词")
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
        .background(shape.fill(SharedDesignTokens.surfaceCard))
        .overlay(shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1))
    }

    private var resultsList: some View {
        ScrollView {
            LazyVStack(spacing: SharedDesignTokens.Space.xs8) {
                if results.isEmpty {
                    CraftSurfaceCardView(isInset: true) {
                        Text("未检索到匹配条目，可尝试输入协议关键字（如 MCP、A2A、DSML、FSRS）。")
                            .font(SharedTypography.subheadline)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                } else {
                    ForEach(results) { item in
                        resultRow(item)
                    }
                }
            }
            .padding(.bottom, SharedDesignTokens.Space.md24)
        }
    }

    private func resultRow(_ item: CommandSearchResult) -> some View {
        let palette = SharedDesignTokens.spacePalette(for: item.pillar.rawValue)

        return Button {
            handleSelection(item)
        } label: {
            CraftSurfaceCardView {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(symbolName: item.pillar.symbolName, palette: palette, size: 34)

                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text(item.title)
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .lineLimit(2)

                        Text(item.subtitle)
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .lineLimit(2)
                    }

                    Spacer(minLength: SharedDesignTokens.Space.xs8)

                    Text(item.badge)
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(palette.accent)
                }
            }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func handleSelection(_ item: CommandSearchResult) {
        appState.selectPillar(item.pillar)
        switch item.kind {
        case .world:
            appState.selectTab(.pathMap)
        case .chapter:
            appState.selectTab(.pathMap)
            if let chapter = appState.manifest?.worlds
                .flatMap(\.chapters)
                .first(where: { "chapter-\($0.id)" == item.id }) {
                appState.push(.chapterPreview(chapter), on: .pathMap)
            }
        case .flashcard:
            appState.selectTab(.reviewClinic)
        }
        dismiss()
    }
}
