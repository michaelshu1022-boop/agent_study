import Foundation

/// Compact FSRS flashcard item shared between the main app (`AgentStudy`)
/// and the zero-Lottie `AgentStudyWidgetExtension` target.
public struct FlashcardItem: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let pillar: PillarID
    public let chapterCode: String
    public let prompt: String
    public let takeaway: String
    public let protocolHint: String

    public init(
        id: String,
        pillar: PillarID,
        chapterCode: String,
        prompt: String,
        takeaway: String,
        protocolHint: String
    ) {
        self.id = id
        self.pillar = pillar
        self.chapterCode = chapterCode
        self.prompt = prompt
        self.takeaway = takeaway
        self.protocolHint = protocolHint
    }
}
