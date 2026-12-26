import Foundation
import OSLog

/// Actor-isolated atomic UTF-8 JSON persistence service for local offline study progress.
/// Recovers cleanly to `StudyProgressSnapshot.initial` when missing or corrupted.
public actor ProgressPersistenceService: ProgressPersistenceServing {
    public nonisolated let fileURL: URL

    private let logger = Logger(subsystem: "com.michaelshu.agentstudy", category: "ProgressPersistence")
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(
        baseDirectoryURL: URL? = nil,
        fileName: String = "agent-study-progress.json"
    ) {
        let directory = baseDirectoryURL ?? URL.documentsDirectory
        self.fileURL = directory.appending(path: fileName)

        let jsonEncoder = JSONEncoder()
        jsonEncoder.dateEncodingStrategy = .iso8601
        jsonEncoder.outputFormatting = [.sortedKeys]
        self.encoder = jsonEncoder

        let jsonDecoder = JSONDecoder()
        jsonDecoder.dateDecodingStrategy = .iso8601
        self.decoder = jsonDecoder
    }

    public func loadProgress() async -> StudyProgressSnapshot {
        let path = fileURL.path(percentEncoded: false)
        guard FileManager.default.fileExists(atPath: path) else {
            return .initial
        }

        do {
            let data = try Data(contentsOf: fileURL)
            return try decoder.decode(StudyProgressSnapshot.self, from: data)
        } catch {
            logger.warning("本地学习进度文件读取或解码失败，已回退到初始状态：\(error.localizedDescription, privacy: .public)")
            return .initial
        }
    }

    public func saveProgress(_ snapshot: StudyProgressSnapshot) async throws {
        let parentDirectory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: parentDirectory,
            withIntermediateDirectories: true
        )
        let encoded = try encoder.encode(snapshot)
        try encoded.write(to: fileURL, options: .atomic)
    }
}
