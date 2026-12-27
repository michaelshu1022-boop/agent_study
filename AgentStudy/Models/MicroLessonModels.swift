import Foundation

/// Canonical decoded curriculum document for a single world (`Resources/Curriculum/<pillar>.json`).
public struct WorldCurriculumDocument: Codable, Hashable, Sendable {
    public let schemaVersion: Int
    public let pillar: PillarID
    public let worldNumber: Int
    public let worldTitle: String
    public let worldBadgeTitle: String
    public let lessons: [MicroLesson]

    public init(
        schemaVersion: Int, pillar: PillarID, worldNumber: Int,
        worldTitle: String, worldBadgeTitle: String, lessons: [MicroLesson]
    ) {
        self.schemaVersion = schemaVersion
        self.pillar = pillar
        self.worldNumber = worldNumber
        self.worldTitle = worldTitle
        self.worldBadgeTitle = worldBadgeTitle
        self.lessons = lessons
    }
}

/// Complete 3–5 minute Craft tactile micro-lesson payload matching `PROJECT.md` Unified World JSON Schema.
public struct MicroLesson: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let pillar: PillarID
    public let code: String
    public let slug: String
    public let title: String
    public let estimatedMinutes: Int
    public let tags: [String]
    public let hookBlock: HookBlock
    public let conceptBlock: ConceptBlock
    public let quickCheck: QuickCheckItem
    public let protocolDrawer: ProtocolDrawerBlock
    public let challenge: LessonChallenge
    public let vaultCard: VaultCardPayload
    public let evolutionTip: EvolutionTip?
    public let fsrsSeed: FSRSSeedCard
    public let codeExample: CodeExampleBlock?

    private enum CodingKeys: String, CodingKey {
        case id, pillar, code, slug, title, estimatedMinutes, tags
        case hookBlock, conceptBlock, quickCheck, protocolDrawer
        case challenge, vaultCard, evolutionTip, fsrsSeed, codeExample
    }

    public init(
        id: String, pillar: PillarID, code: String, slug: String, title: String,
        estimatedMinutes: Int, tags: [String], hookBlock: HookBlock,
        conceptBlock: ConceptBlock, quickCheck: QuickCheckItem,
        protocolDrawer: ProtocolDrawerBlock, challenge: LessonChallenge,
        vaultCard: VaultCardPayload, evolutionTip: EvolutionTip? = nil,
        fsrsSeed: FSRSSeedCard, codeExample: CodeExampleBlock? = nil
    ) {
        self.id = id; self.pillar = pillar; self.code = code; self.slug = slug
        self.title = title; self.estimatedMinutes = estimatedMinutes; self.tags = tags
        self.hookBlock = hookBlock; self.conceptBlock = conceptBlock
        self.quickCheck = quickCheck; self.protocolDrawer = protocolDrawer
        self.challenge = challenge; self.vaultCard = vaultCard
        self.evolutionTip = evolutionTip; self.fsrsSeed = fsrsSeed
        self.codeExample = codeExample
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        pillar = try c.decode(PillarID.self, forKey: .pillar)
        code = try c.decode(String.self, forKey: .code)
        slug = try c.decode(String.self, forKey: .slug)
        title = try c.decode(String.self, forKey: .title)
        estimatedMinutes = try c.decode(Int.self, forKey: .estimatedMinutes)
        tags = try c.decode([String].self, forKey: .tags)
        hookBlock = try c.decode(HookBlock.self, forKey: .hookBlock)
        conceptBlock = try c.decode(ConceptBlock.self, forKey: .conceptBlock)
        quickCheck = try c.decode(QuickCheckItem.self, forKey: .quickCheck)
        protocolDrawer = try c.decode(ProtocolDrawerBlock.self, forKey: .protocolDrawer)
        challenge = try c.decode(LessonChallenge.self, forKey: .challenge)
        vaultCard = try c.decode(VaultCardPayload.self, forKey: .vaultCard)
        evolutionTip = try c.decodeIfPresent(EvolutionTip.self, forKey: .evolutionTip)
        fsrsSeed = try c.decode(FSRSSeedCard.self, forKey: .fsrsSeed)
        codeExample = try c.decodeIfPresent(CodeExampleBlock.self, forKey: .codeExample)
    }

    /// Returns authored `codeExample` if present, or synthesizes a dark code card from `conceptBlock` + `protocolDrawer`.
    public var resolvedCodeExample: CodeExampleBlock {
        if let codeExample { return codeExample }
        let primaryCode = conceptBlock.modelViewMono.trimmingCharacters(in: .whitespacesAndNewlines)
        let snippet = primaryCode.isEmpty ? protocolDrawer.monoPayload : primaryCode
        let label = conceptBlock.modelViewLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        let annotationLines = protocolDrawer.annotations.map { "[\($0.marker)] \($0.label): \($0.detail)" }
        return CodeExampleBlock(
            title: label.isEmpty ? protocolDrawer.drawerTitle : label,
            language: Self.inferCodeLanguage(snippet: snippet, label: protocolDrawer.protocolLabel),
            code: snippet,
            simulatedOutput: annotationLines.isEmpty ? protocolDrawer.monoPayload : annotationLines.joined(separator: "\n"),
            outputLabel: "运行输出"
        )
    }

    private static func inferCodeLanguage(snippet: String, label: String) -> String {
        let lower = label.lowercased()
        let trimmed = snippet.trimmingCharacters(in: .whitespacesAndNewlines)
        if lower.contains("http") || trimmed.hasPrefix("POST ") || trimmed.hasPrefix("GET ")
            || trimmed.hasPrefix("HTTP/") || trimmed.contains("Mcp-Method:") { return "http" }
        if lower.contains("python") || trimmed.contains("def ") || trimmed.contains("while ")
            || trimmed.contains("import ") { return "python" }
        if lower.contains("yaml") || trimmed.hasPrefix("---") { return "yaml" }
        if lower.contains("bash") || lower.contains("shell") || trimmed.hasPrefix("$ ")
            || trimmed.hasPrefix("curl ") || trimmed.hasPrefix("git ") { return "bash" }
        return "json"
    }
}

/// Opening wild-human Craft callout block introducing the lesson's core engineering hook.
public struct HookBlock: Codable, Hashable, Sendable {
    public let kickerMono: String
    public let sfSymbol: String
    public let headline: String
    public let body: String

    public init(kickerMono: String, sfSymbol: String, headline: String, body: String) {
        self.kickerMono = kickerMono
        self.sfSymbol = sfSymbol
        self.headline = headline
        self.body = body
    }
}

/// Dual-perspective editorial concept block pairing human-facing UI with raw model wire payloads.
public struct ConceptBlock: Codable, Hashable, Sendable {
    public let sectionTitle: String
    public let plainExplanation: String
    public let humanViewLabel: String
    public let humanViewSummary: String
    public let modelViewLabel: String
    public let modelViewMono: String
    public let keyPoints: [String]

    public init(
        sectionTitle: String, plainExplanation: String,
        humanViewLabel: String, humanViewSummary: String,
        modelViewLabel: String, modelViewMono: String, keyPoints: [String]
    ) {
        self.sectionTitle = sectionTitle
        self.plainExplanation = plainExplanation
        self.humanViewLabel = humanViewLabel
        self.humanViewSummary = humanViewSummary
        self.modelViewLabel = modelViewLabel
        self.modelViewMono = modelViewMono
        self.keyPoints = keyPoints
    }
}

/// Lightweight 20-second intuition check embedded mid-lesson before opening the protocol drawer.
public struct QuickCheckItem: Codable, Hashable, Sendable {
    public let prompt: String
    public let options: [String]
    public let correctIndex: Int
    public let explanation: String

    public init(prompt: String, options: [String], correctIndex: Int, explanation: String) {
        self.prompt = prompt
        self.options = options
        self.correctIndex = correctIndex
        self.explanation = explanation
    }
}

/// Collapsible `SF Mono` wire-trace drawer inspecting the exact underlying protocol packet.
public struct ProtocolDrawerBlock: Codable, Hashable, Sendable {
    public let drawerTitle: String
    public let protocolLabel: String
    public let monoPayload: String
    public let annotations: [ProtocolAnnotation]

    public init(
        drawerTitle: String, protocolLabel: String,
        monoPayload: String, annotations: [ProtocolAnnotation]
    ) {
        self.drawerTitle = drawerTitle
        self.protocolLabel = protocolLabel
        self.monoPayload = monoPayload
        self.annotations = annotations
    }
}

/// Numbered protocol annotation anchored to a specific field inside `ProtocolDrawerBlock.monoPayload`.
public struct ProtocolAnnotation: Codable, Hashable, Identifiable, Sendable {
    public let marker: String
    public let label: String
    public let detail: String

    public var id: String { "\(marker)-\(label)" }

    public init(marker: String, label: String, detail: String) {
        self.marker = marker
        self.label = label
        self.detail = detail
    }
}

/// Canonical interactive challenge archetypes supported by `InteractiveLabs` and `MicroLesson`.
public enum ChallengeArchetype: String, CaseIterable, Codable, Hashable, Sendable {
    case packetAssembly = "packet_assembly"
    case toxicLineHunt = "toxic_line_hunt"
    case protocolRoutingStepper = "protocol_routing_stepper"
    case guardSwitchReplay = "guard_switch_replay"
    case clinicTriage = "clinic_triage"

    public var displayTitle: String {
        switch self {
        case .packetAssembly: "协议流程排序"
        case .toxicLineHunt: "安全漏洞排查"
        case .protocolRoutingStepper: "状态机推演"
        case .guardSwitchReplay: "运行护栏模拟"
        case .clinicTriage: "故障排查练习"
        }
    }

    public var symbolName: String {
        switch self {
        case .packetAssembly: "puzzlepiece.extension.fill"
        case .toxicLineHunt: "exclamationmark.shield.fill"
        case .protocolRoutingStepper: "arrow.triangle.branch"
        case .guardSwitchReplay: "slider.horizontal.3"
        case .clinicTriage: "wrench.and.screwdriver.fill"
        }
    }
}

/// Thumb-zone interactive challenge block attached to every micro-lesson.
public struct LessonChallenge: Codable, Hashable, Sendable {
    public let archetype: ChallengeArchetype
    public let instruction: String
    public let items: [ChallengeItem]
    public let correctItemIDs: [String]
    public let requiresExactOrder: Bool
    public let successCelebration: String
    public let coaching: CoachingFeedback
    public let template: ExerciseTemplateKind?
    public let exercisePayload: ExerciseTemplatePayload?

    private enum CodingKeys: String, CodingKey {
        case archetype, instruction, items, correctItemIDs, requiresExactOrder
        case successCelebration, coaching, template, exercisePayload
    }

    public init(
        archetype: ChallengeArchetype, instruction: String, items: [ChallengeItem],
        correctItemIDs: [String], requiresExactOrder: Bool,
        successCelebration: String, coaching: CoachingFeedback,
        template: ExerciseTemplateKind? = nil,
        exercisePayload: ExerciseTemplatePayload? = nil
    ) {
        self.archetype = archetype
        self.instruction = instruction
        self.items = items
        self.correctItemIDs = correctItemIDs
        self.requiresExactOrder = requiresExactOrder
        self.successCelebration = successCelebration
        self.coaching = coaching
        self.template = template
        self.exercisePayload = exercisePayload
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        archetype = try c.decode(ChallengeArchetype.self, forKey: .archetype)
        instruction = try c.decode(String.self, forKey: .instruction)
        items = try c.decode([ChallengeItem].self, forKey: .items)
        correctItemIDs = try c.decode([String].self, forKey: .correctItemIDs)
        requiresExactOrder = try c.decode(Bool.self, forKey: .requiresExactOrder)
        successCelebration = try c.decode(String.self, forKey: .successCelebration)
        coaching = try c.decode(CoachingFeedback.self, forKey: .coaching)
        template = try c.decodeIfPresent(ExerciseTemplateKind.self, forKey: .template)
        exercisePayload = try c.decodeIfPresent(ExerciseTemplatePayload.self, forKey: .exercisePayload)
    }

    /// Returns explicit `template` when authored, or deterministically maps from legacy `archetype`.
    public var resolvedTemplate: ExerciseTemplateKind {
        if let template { return template }
        return switch archetype {
        case .packetAssembly: .parsonsCodeBuilder
        case .toxicLineHunt: .debugLineHunt
        case .protocolRoutingStepper: .traceStepPredict
        case .guardSwitchReplay: .paramGuardSimulator
        case .clinicTriage: .pipelineOrdering
        }
    }
}

/// Tappable protocol capsule, code line, guardrail switch, or triage option inside a challenge.
public struct ChallengeItem: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let label: String
    public let detail: String?

    public init(id: String, label: String, detail: String? = nil) {
        self.id = id
        self.label = label
        self.detail = detail
    }
}

/// Zero-heart-penalty three-part veteran coaching feedback displayed when a challenge attempt misses.
public struct CoachingFeedback: Codable, Hashable, Sendable {
    public let whatHit: String
    public let prodBlast: String
    public let mantra: String

    public init(whatHit: String, prodBlast: String, mantra: String) {
        self.whatHit = whatHit
        self.prodBlast = prodBlast
        self.mantra = mantra
    }
}

/// Collectible Craft Vault card (`#01`–`#56`) unlocked upon completing a micro-lesson.
public struct VaultCardPayload: Codable, Hashable, Sendable {
    public let number: Int
    public let title: String
    public let oneLineMantra: String
    public let plainSummary: String
    public let protocolTemplate: String
    public let productionChecklist: [String]
    public let tags: [String]

    public var formattedNumber: String {
        number < 10 ? "#0\(number)" : "#\(number)"
    }

    public init(
        number: Int, title: String, oneLineMantra: String, plainSummary: String,
        protocolTemplate: String, productionChecklist: [String], tags: [String]
    ) {
        self.number = number
        self.title = title
        self.oneLineMantra = oneLineMantra
        self.plainSummary = plainSummary
        self.protocolTemplate = protocolTemplate
        self.productionChecklist = productionChecklist
        self.tags = tags
    }
}

/// Cross-version protocol/framework evolution tip highlighting legacy vs. modern production standards.
public struct EvolutionTip: Codable, Hashable, Sendable {
    public let badgeMono: String
    public let title: String
    public let legacyBehavior: String
    public let modernStandard: String
    public let migrationAction: String

    public init(
        badgeMono: String, title: String, legacyBehavior: String,
        modernStandard: String, migrationAction: String
    ) {
        self.badgeMono = badgeMono
        self.title = title
        self.legacyBehavior = legacyBehavior
        self.modernStandard = modernStandard
        self.migrationAction = migrationAction
    }
}

/// Spaced-repetition FSRS seed card generated from each micro-lesson.
public struct FSRSSeedCard: Codable, Hashable, Identifiable, Sendable {
    public let cardId: String
    public let frontPrompt: String
    public let backAnswer: String
    public let protocolHint: String
    public let initialIntervalsDays: [Int]

    public var id: String { cardId }

    public init(
        cardId: String, frontPrompt: String, backAnswer: String,
        protocolHint: String, initialIntervalsDays: [Int]
    ) {
        self.cardId = cardId
        self.frontPrompt = frontPrompt
        self.backAnswer = backAnswer
        self.protocolHint = protocolHint
        self.initialIntervalsDays = initialIntervalsDays
    }
}

/// Flattened Craft Vault catalog entry combining world/chapter metadata with its collectible card.
public struct VaultCardCatalogEntry: Codable, Hashable, Identifiable, Sendable {
    public let pillar: PillarID
    public let chapterID: String
    public let chapterCode: String
    public let chapterTitle: String
    public let estimatedMinutes: Int
    public let card: VaultCardPayload
    public let evolutionTip: EvolutionTip?

    public var id: Int { card.number }
    public var cardNumber: Int { card.number }
    public var hasEvolutionTip: Bool { evolutionTip != nil }

    public init(
        pillar: PillarID, chapterID: String, chapterCode: String, chapterTitle: String,
        estimatedMinutes: Int, card: VaultCardPayload, evolutionTip: EvolutionTip? = nil
    ) {
        self.pillar = pillar
        self.chapterID = chapterID
        self.chapterCode = chapterCode
        self.chapterTitle = chapterTitle
        self.estimatedMinutes = estimatedMinutes
        self.card = card
        self.evolutionTip = evolutionTip
    }
}
