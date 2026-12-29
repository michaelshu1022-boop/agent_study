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
            backupCorruptedFileIfPresent()
            logger.error("本地学习进度文件读取或解码失败，已备份损坏文件并回退到初始状态：\(error.localizedDescription, privacy: .public)")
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

    private func backupCorruptedFileIfPresent() {
        let fm = FileManager.default
        let sourcePath = fileURL.path(percentEncoded: false)
        guard fm.fileExists(atPath: sourcePath) else { return }

        let parentDir = fileURL.deletingLastPathComponent()
        let stamp = Self.backupTimestamp(for: .now)
        let backupPrefix = "agent-study-progress.corrupted-"
        let backupURL = parentDir.appending(path: "\(backupPrefix)\(stamp).json")

        do {
            if fm.fileExists(atPath: backupURL.path(percentEncoded: false)) {
                try fm.removeItem(at: backupURL)
            }
            try fm.copyItem(at: fileURL, to: backupURL)
            logger.warning("已备份损坏的进度文件至：\(backupURL.lastPathComponent, privacy: .public)")

            let entries = (try? fm.contentsOfDirectory(
                at: parentDir,
                includingPropertiesForKeys: nil
            )) ?? []
            let backups = entries
                .filter { $0.lastPathComponent.hasPrefix(backupPrefix) && $0.pathExtension == "json" }
                .sorted { $0.lastPathComponent > $1.lastPathComponent }
            for obsolete in backups.dropFirst(3) {
                try? fm.removeItem(at: obsolete)
            }
        } catch {
            logger.error("备份损坏的进度文件失败：\(error.localizedDescription, privacy: .public)")
        }
    }

    private static func backupTimestamp(for date: Date) -> String {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let c = utc.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        func pad(_ v: Int?, width: Int = 2) -> String {
            let s = "\(max(0, v ?? 0))"
            return s.count >= width ? s : String(repeating: "0", count: width - s.count) + s
        }
        return "\(pad(c.year, width: 4))\(pad(c.month))\(pad(c.day))-\(pad(c.hour))\(pad(c.minute))\(pad(c.second))"
    }
}
