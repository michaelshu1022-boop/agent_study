import Foundation

/// Version metadata describing either the local bundled curriculum pack or a remote OTA manifest.
public struct CurriculumPackVersionInfo: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let packVersion: String
    public let unitCount: Int
    public let chapterCount: Int
    public let knowledgeBaseline: String
    public let releaseSummary: String
    public let sourceDescription: String

    public init(
        schemaVersion: Int, packVersion: String, unitCount: Int, chapterCount: Int,
        knowledgeBaseline: String, releaseSummary: String, sourceDescription: String
    ) {
        self.schemaVersion = schemaVersion; self.packVersion = packVersion
        self.unitCount = unitCount; self.chapterCount = chapterCount
        self.knowledgeBaseline = knowledgeBaseline; self.releaseSummary = releaseSummary
        self.sourceDescription = sourceDescription
    }

    /// Safe baseline matching the bundled 7-unit, 56-chapter Plan A offline curriculum pack.
    public static let bundledFallback = CurriculumPackVersionInfo(
        schemaVersion: 1,
        packVersion: "Agentic AI · Plan A v5.0",
        unitCount: 7,
        chapterCount: 56,
        knowledgeBaseline: "DeepLearning.AI Agentic AI 五大模块 + LLM 入门 + 2026 生产工程（MCP · CodeAct · 2×2 Eval · LangGraph · OWASP ASI）",
        releaseSummary: "已内置完整 7 单元 56 课、56 张复习闪卡与互动实验（Agentic AI · Plan A v5.0），离线环境下可完整使用。",
        sourceDescription: "应用内置离线课程包"
    )
}

/// Outcome returned by an offline-first curriculum pack version check.
public enum CurriculumUpdateCheckResult: Equatable, Sendable {
    case upToDate(local: CurriculumPackVersionInfo, checkedAt: Date)
    case updateAvailable(local: CurriculumPackVersionInfo, remote: CurriculumPackVersionInfo, checkedAt: Date)
    case offlineMode(local: CurriculumPackVersionInfo, reason: String, checkedAt: Date)

    public var localInfo: CurriculumPackVersionInfo {
        switch self {
        case .upToDate(let local, _): local
        case .updateAvailable(let local, _, _): local
        case .offlineMode(let local, _, _): local
        }
    }

    public var checkedAt: Date {
        switch self {
        case .upToDate(_, let checkedAt): checkedAt
        case .updateAvailable(_, _, let checkedAt): checkedAt
        case .offlineMode(_, _, let checkedAt): checkedAt
        }
    }
}

/// Optional OTA endpoint configuration, defaulting to strictly offline with zero network calls.
public struct RemoteCurriculumManifestConfig: Codable, Equatable, Sendable {
    public var manifestURLString: String
    public var isRemoteCheckEnabled: Bool

    public static let offlineDefault = RemoteCurriculumManifestConfig(manifestURLString: "", isRemoteCheckEnabled: false)

    public init(manifestURLString: String = "", isRemoteCheckEnabled: Bool = false) {
        self.manifestURLString = manifestURLString
        self.isRemoteCheckEnabled = isRemoteCheckEnabled
    }
}

/// Sendable abstraction for inspecting local curriculum pack metadata and checking optional OTA manifests.
public protocol CurriculumUpdateChecking: Sendable {
    func loadLocalPackInfo() -> CurriculumPackVersionInfo
    func checkForUpdates(config: RemoteCurriculumManifestConfig) async -> CurriculumUpdateCheckResult
}

/// Offline-first OTA curriculum manifest checker that reads the real bundled `curriculum-manifest.json`
/// and only performs short-timeout HTTPS checks when explicitly enabled by the user.
public struct OfflineCurriculumUpdateChecker: CurriculumUpdateChecking, Sendable {
    private let localManifestURL: URL?
    private let timeoutSeconds: TimeInterval

    public init(bundle: Bundle = .main, timeoutSeconds: TimeInterval = 6.0) {
        self.localManifestURL = bundle.url(forResource: "curriculum-manifest", withExtension: "json", subdirectory: "Curriculum")
            ?? bundle.url(forResource: "curriculum-manifest", withExtension: "json")
        self.timeoutSeconds = max(2.0, timeoutSeconds)
    }

    public init(localManifestURL: URL?, timeoutSeconds: TimeInterval = 6.0) {
        self.localManifestURL = localManifestURL
        self.timeoutSeconds = max(2.0, timeoutSeconds)
    }

    public func loadLocalPackInfo() -> CurriculumPackVersionInfo {
        guard let url = localManifestURL,
              let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(ManifestProbeDTO.self, from: data)
        else { return .bundledFallback }
        return payload.toVersionInfo(defaultSource: "应用内置离线课程包", fallback: .bundledFallback)
    }

    public func checkForUpdates(config: RemoteCurriculumManifestConfig) async -> CurriculumUpdateCheckResult {
        let local = loadLocalPackInfo()
        let checkedAt = Date.now

        guard config.isRemoteCheckEnabled else {
            return .offlineMode(local: local, reason: "当前处于离线优先模式，未发起远端网络请求，本地课程包可直接学习。", checkedAt: checkedAt)
        }

        let trimmed = config.manifestURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .offlineMode(local: local, reason: "尚未填写远端清单地址，已自动保持本地离线模式。", checkedAt: checkedAt)
        }

        guard let remoteURL = URL(string: trimmed),
              remoteURL.scheme?.lowercased() == "https",
              let host = remoteURL.host, !host.isEmpty
        else {
            return .offlineMode(local: local, reason: "远端更新源仅支持有效的 HTTPS 地址，已保持离线模式以确保安全。", checkedAt: checkedAt)
        }

        return await fetchRemoteManifest(from: remoteURL, local: local, checkedAt: checkedAt)
    }

    private func fetchRemoteManifest(
        from url: URL, local: CurriculumPackVersionInfo, checkedAt: Date
    ) async -> CurriculumUpdateCheckResult {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeoutSeconds
        configuration.timeoutIntervalForResource = timeoutSeconds
        configuration.waitsForConnectivity = false
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeoutSeconds)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, (200..<300).contains(httpResponse.statusCode) else {
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                return .offlineMode(local: local, reason: "远端服务返回异常状态（HTTP \(status)），已自动回退为离线模式。", checkedAt: checkedAt)
            }
            let payload = try JSONDecoder().decode(ManifestProbeDTO.self, from: data)
            let remote = payload.toVersionInfo(defaultSource: url.host ?? "远端 HTTPS 清单", fallback: local)
            return Self.isRemoteNewer(remote, than: local)
                ? .updateAvailable(local: local, remote: remote, checkedAt: checkedAt)
                : .upToDate(local: local, checkedAt: checkedAt)
        } catch {
            return .offlineMode(local: local, reason: "未能连接远端更新源或清单解析失败，本地离线课程包不受影响。", checkedAt: checkedAt)
        }
    }

    internal static func isRemoteNewer(_ remote: CurriculumPackVersionInfo, than local: CurriculumPackVersionInfo) -> Bool {
        if remote.schemaVersion != local.schemaVersion { return remote.schemaVersion > local.schemaVersion }
        let versionOrder = compareVersionStrings(remote.packVersion, local.packVersion)
        if versionOrder != 0 { return versionOrder > 0 }
        return remote.chapterCount > local.chapterCount || remote.unitCount > local.unitCount
    }

    private static func compareVersionStrings(_ lhs: String, _ rhs: String) -> Int {
        let lhsParts = lhs.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        let rhsParts = rhs.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        let maxCount = max(lhsParts.count, rhsParts.count)
        guard maxCount > 0 else { return lhs == rhs ? 0 : (lhs > rhs ? 1 : -1) }
        for index in 0..<maxCount {
            let left = index < lhsParts.count ? lhsParts[index] : 0
            let right = index < rhsParts.count ? rhsParts[index] : 0
            if left != right { return left > right ? 1 : -1 }
        }
        return 0
    }
}

private struct ManifestProbeDTO: Decodable {
    struct WorldStub: Decodable {
        struct ChapterStub: Decodable { let id: String? }
        let chapters: [ChapterStub]?
    }

    let schemaVersion: Int?; let packVersion: String?
    let totalWorlds: Int?; let unitCount: Int?
    let totalChapters: Int?; let chapterCount: Int?
    let knowledgeBaseline: String?; let releaseSummary: String?; let sourceDescription: String?
    let worlds: [WorldStub]?

    func toVersionInfo(defaultSource: String, fallback: CurriculumPackVersionInfo) -> CurriculumPackVersionInfo {
        let countedUnits = worlds?.count ?? 0
        let countedChapters = worlds?.reduce(0) { $0 + ($1.chapters?.count ?? 0) } ?? 0
        let resolvedUnits = unitCount ?? totalWorlds ?? (countedUnits > 0 ? countedUnits : fallback.unitCount)
        let resolvedChapters = chapterCount ?? totalChapters ?? (countedChapters > 0 ? countedChapters : fallback.chapterCount)
        let resolvedSummary = clean(releaseSummary) ?? "包含 \(resolvedUnits) 单元、\(resolvedChapters) 课完整离线课程与实战内容。"
        return CurriculumPackVersionInfo(
            schemaVersion: max(1, schemaVersion ?? fallback.schemaVersion),
            packVersion: clean(packVersion) ?? fallback.packVersion,
            unitCount: max(0, resolvedUnits),
            chapterCount: max(0, resolvedChapters),
            knowledgeBaseline: clean(knowledgeBaseline) ?? fallback.knowledgeBaseline,
            releaseSummary: resolvedSummary,
            sourceDescription: clean(sourceDescription) ?? defaultSource
        )
    }

    private func clean(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}
