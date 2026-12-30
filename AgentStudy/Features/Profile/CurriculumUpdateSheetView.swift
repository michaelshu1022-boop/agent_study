import SwiftUI

/// Borderless sheet surfacing local bundled curriculum pack version details and an
/// offline-first OTA update check seam from `ProfileOverviewScreenView`.
public struct CurriculumUpdateSheetView: View {
    private static let remoteEnabledKey = "agentstudy.curriculum.remoteCheckEnabled"
    private static let remoteURLKey = "agentstudy.curriculum.remoteManifestURL"

    private let activePillar: PillarID
    private let checker: any CurriculumUpdateChecking

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var localPackInfo: CurriculumPackVersionInfo
    @State private var checkResult: CurriculumUpdateCheckResult?
    @State private var isChecking = false
    @State private var isRemoteSectionExpanded = false
    @State private var remoteConfig: RemoteCurriculumManifestConfig

    public init(
        activePillar: PillarID = .llmFoundations,
        checker: any CurriculumUpdateChecking = OfflineCurriculumUpdateChecker(),
        initialConfig: RemoteCurriculumManifestConfig? = nil
    ) {
        self.activePillar = activePillar
        self.checker = checker
        self._localPackInfo = State(initialValue: checker.loadLocalPackInfo())
        self._remoteConfig = State(initialValue: initialConfig ?? Self.loadPersistedConfig())
    }

    private var activePalette: PathUnitVisualPalette { PathUnitVisualPalette.palette(for: activePillar) }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    localPackCard
                    if let checkResult { resultFeedbackCard(result: checkResult) }
                    checkStatusButton
                    remoteExtensionSection
                }
                .padding(SharedDesignTokens.Space.sm16)
                .frame(maxWidth: 680, alignment: .leading).frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
            .navigationTitle("课程包与版本")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onChange(of: remoteConfig) { _, newValue in Self.persistConfig(newValue) }
    }

    private var localPackCard: some View {
        let statusBadge = currentStatusBadge
        let titleView = Text(localPackInfo.sourceDescription)
            .font(SharedTypography.cardTitle.weight(.bold))
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .accessibilityAddTraits(.isHeader)

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                        titleView; Spacer(minLength: SharedDesignTokens.Space.xs8); statusBadge
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { titleView; statusBadge }
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    metadataRow(label: "课程包版本", value: formattedPackVersion(localPackInfo.packVersion), isMonospaced: true)
                    metadataRow(label: "清单格式", value: "Schema v\(localPackInfo.schemaVersion)", isMonospaced: true)
                    metadataRow(label: "课程规模", value: "\(localPackInfo.unitCount) 单元 · \(localPackInfo.chapterCount) 课", isMonospaced: false)
                    metadataRow(label: "知识基线", value: localPackInfo.knowledgeBaseline, isMonospaced: false)
                }
                Text(localPackInfo.releaseSummary)
                    .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var currentStatusBadge: SemanticStatusBadgeView {
        guard let checkResult else {
            return SemanticStatusBadgeView(label: "离线就绪", tone: .neutral, systemImage: "internaldrive.fill")
        }
        switch checkResult {
        case .upToDate: return SemanticStatusBadgeView(label: "已是最新", tone: .verified)
        case .updateAvailable(_, let remote, _): return SemanticStatusBadgeView(label: "可更新 \(formattedPackVersion(remote.packVersion))", tone: .warning)
        case .offlineMode: return SemanticStatusBadgeView(label: "离线模式", tone: .neutral, systemImage: "wifi.slash")
        }
    }

    private func formattedPackVersion(_ version: String) -> String {
        let trimmed = version.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return version }
        let lower = trimmed.lowercased()
        if lower.hasPrefix("v") || lower.contains(" v") {
            return trimmed
        }
        return "v\(trimmed)"
    }

    private func metadataRow(label: String, value: String, isMonospaced: Bool) -> some View {
        let valueFont: Font = isMonospaced ? SharedTypography.protocolBadge : .system(.footnote, design: .rounded).weight(.semibold)
        let labelView = Text(label).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
        let valueView = Text(value).font(valueFont).monospacedDigit().foregroundStyle(SharedDesignTokens.inkPrimary)

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
                labelView; Spacer(minLength: SharedDesignTokens.Space.xs8)
                valueView.multilineTextAlignment(.trailing)
            }
            VStack(alignment: .leading, spacing: 2) {
                labelView; valueView.fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label)，\(value)")
    }

    private func resultFeedbackCard(result: CurriculumUpdateCheckResult) -> some View {
        let timestamp = result.checkedAt.formatted(date: .omitted, time: .shortened)
        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                switch result {
                case .upToDate(let local, _):
                    Text("本地课程包 \(formattedPackVersion(local.packVersion)) 已与远端基线保持一致。")
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                case .updateAvailable(_, let remote, _):
                    Text("检测到远端新版本 \(formattedPackVersion(remote.packVersion))（\(remote.unitCount) 单元 · \(remote.chapterCount) 课）。")
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                    Text(remote.releaseSummary)
                        .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                case .offlineMode(_, let reason, _):
                    Text(reason)
                        .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("最近检查时间：\(timestamp)")
                    .font(SharedTypography.footnote).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
            }
        }
    }

    private var checkStatusButton: some View {
        let buttonShape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button { runUpdateCheck() } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                if isChecking {
                    ProgressView().tint(Color.white).accessibilityHidden(true)
                } else {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(Color.white).accessibilityHidden(true)
                }
                Text(isChecking ? "正在检查课程包状态…" : "检查课程包状态")
                    .font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(Color.white)
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                ZStack {
                    buttonShape.fill(activePalette.lip).offset(y: 4)
                    buttonShape.fill(activePalette.face)
                    if colorScheme == .dark {
                        buttonShape.strokeBorder(activePalette.darkForeground.opacity(0.75), lineWidth: 1.5)
                    }
                }
            }
            .padding(.bottom, 4).contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
        .disabled(isChecking)
        .accessibilityLabel(isChecking ? "正在检查课程包状态" : "检查课程包状态")
        .accessibilityHint("核验本地离线课程包与可选远端更新源状态")
    }

    private var remoteExtensionSection: some View {
        let fieldShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let adaptiveAccent = activePalette.readableForeground(for: colorScheme)

        return CraftSurfaceCardView(isInset: true) {
            DisclosureGroup(isExpanded: $isRemoteSectionExpanded) {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    Toggle(isOn: $remoteConfig.isRemoteCheckEnabled) {
                        Text("启用远端 HTTPS 版本检查")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                    }
                    .tint(adaptiveAccent).frame(minHeight: SharedDesignTokens.minimumTapTarget)

                    if remoteConfig.isRemoteCheckEnabled {
                        TextField(
                            "",
                            text: $remoteConfig.manifestURLString,
                            prompt: Text("https://example.com/curriculum-manifest.json")
                                .foregroundStyle(SharedDesignTokens.inkSecondary)
                        )
                            .font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkPrimary)
                            .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                            .padding(.horizontal, SharedDesignTokens.Space.compact12)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                            .background { fieldShape.fill(SharedDesignTokens.surfaceCard) }
                            .overlay { fieldShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                            .accessibilityLabel("远端课程清单 HTTPS 地址")
                    }

                    Text("默认关闭以保证离线优先。即使远端不可达，也会自动保留本地内置课程包，不影响学习进度。")
                        .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, SharedDesignTokens.Space.xs8)
            } label: {
                Text("远端更新源（可选扩展位）")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            }
            .tint(adaptiveAccent)
        }
    }

    private func runUpdateCheck() {
        guard !isChecking else { return }
        isChecking = true
        let activeConfig = remoteConfig
        Task {
            let result = await checker.checkForUpdates(config: activeConfig)
            localPackInfo = result.localInfo
            checkResult = result
            isChecking = false
        }
    }

    private static func loadPersistedConfig() -> RemoteCurriculumManifestConfig {
        let d = UserDefaults.standard
        return RemoteCurriculumManifestConfig(manifestURLString: d.string(forKey: remoteURLKey) ?? "", isRemoteCheckEnabled: d.bool(forKey: remoteEnabledKey))
    }

    private static func persistConfig(_ config: RemoteCurriculumManifestConfig) {
        let d = UserDefaults.standard
        d.set(config.isRemoteCheckEnabled, forKey: remoteEnabledKey)
        d.set(config.manifestURLString, forKey: remoteURLKey)
    }
}
