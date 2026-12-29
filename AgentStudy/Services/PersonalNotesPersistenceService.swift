import Foundation
import OSLog

/// Persistence contract for storing user-authored notes and collections independently
/// from `StudyProgressSnapshot` and the `<= 16 KB` Widget App Group snapshot.
public protocol PersonalNotesPersisting: Sendable {
    func loadSnapshot() throws -> PersonalNotesSnapshot?
    func loadSnapshotWithMigrationStatus() throws -> (snapshot: PersonalNotesSnapshot, didMigrate: Bool)?
    func saveSnapshot(_ snapshot: PersonalNotesSnapshot) throws
}

public extension PersonalNotesPersisting {
    func loadSnapshotWithMigrationStatus() throws -> (snapshot: PersonalNotesSnapshot, didMigrate: Bool)? {
        guard let snapshot = try loadSnapshot() else { return nil }
        return (snapshot: snapshot, didMigrate: false)
    }
}

/// Atomic UTF-8 JSON persistence service writing personal notes to
/// `Application Support/AgentStudy/agent-study-notes.json`.
public struct PersonalNotesPersistenceService: PersonalNotesPersisting, Sendable {
    private static let logger = Logger(
        subsystem: "com.michaelshu.agentstudy",
        category: "PersonalNotesPersistence"
    )

    private struct SchemaProbe: Decodable {
        let schemaVersion: Int?
    }

    public let fileURL: URL

    public init(
        baseDirectoryURL: URL? = nil,
        fileName: String = "agent-study-notes.json"
    ) {
        let directory: URL
        if let baseDirectoryURL {
            directory = baseDirectoryURL
        } else {
            let appSupport = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first ?? URL.documentsDirectory
            directory = appSupport.appending(path: "AgentStudy", directoryHint: .isDirectory)
        }
        self.fileURL = directory.appending(path: fileName)
    }

    public func loadSnapshot() throws -> PersonalNotesSnapshot? {
        try loadSnapshotWithMigrationStatus()?.snapshot
    }

    public func loadSnapshotWithMigrationStatus() throws -> (snapshot: PersonalNotesSnapshot, didMigrate: Bool)? {
        let path = fileURL.path(percentEncoded: false)
        guard FileManager.default.fileExists(atPath: path) else {
            return nil
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = makeDecoder()
            let probe = try? decoder.decode(SchemaProbe.self, from: data)
            let decodedSchemaVersion = probe?.schemaVersion ?? 1
            let snapshot = try decoder.decode(PersonalNotesSnapshot.self, from: data)
            let didMigrate = decodedSchemaVersion < PersonalNotesSnapshot.currentSchemaVersion
            return (snapshot: snapshot, didMigrate: didMigrate)
        } catch {
            Self.logger.error("读取个人笔记文件失败：\(error.localizedDescription, privacy: .public)")
            throw error
        }
    }

    public func saveSnapshot(_ snapshot: PersonalNotesSnapshot) throws {
        do {
            let parentDirectory = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(
                at: parentDirectory,
                withIntermediateDirectories: true
            )
            let encoder = makeEncoder()
            let data = try encoder.encode(snapshot)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            Self.logger.error("保存个人笔记文件失败：\(error.localizedDescription, privacy: .public)")
            throw error
        }
    }

    private func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
