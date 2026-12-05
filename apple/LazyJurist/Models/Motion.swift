import Foundation

/// A ruling the player can choose. Raw values match the web game's data and saved history.
enum Ruling: String, Codable, CaseIterable, Sendable {
    case grant
    case deny
}

/// The ruling a motion expects. `either` marks a contested (split) motion.
enum CorrectRuling: String, Codable, Sendable {
    case grant
    case deny
    case either
}

enum Difficulty: String, Codable, CaseIterable, Sendable {
    case easy
    case medium
    case hard

    /// Challenge-mode seconds before overtime begins.
    var timeLimit: Int {
        switch self {
        case .easy: 45
        case .medium: 55
        case .hard: 65
        }
    }
}

struct Authority: Codable, Hashable, Sendable {
    let label: String
    let url: URL
}

/// Values keyed by ruling, e.g. `{"grant": ..., "deny": ...}` in the source data.
struct RulingPair<Value: Codable & Hashable & Sendable>: Codable, Hashable, Sendable {
    let grant: Value
    let deny: Value

    subscript(ruling: Ruling) -> Value {
        ruling == .grant ? grant : deny
    }
}

struct Motion: Codable, Identifiable, Hashable, Sendable {
    /// Permanent identifier, e.g. `evidence-001`. Progress is stored under this key.
    let id: String
    let title: String
    let difficulty: Difficulty
    let party: String
    let flavor: String
    let explanation: String
    let citation: String
    let correctRuling: CorrectRuling
    let ruling: RulingPair<String>
    let consequence: RulingPair<String>
    let repEffect: RulingPair<Int>
    let legacyTitles: [String]
    let topic: String
    let jurisdiction: String
    let lastReviewed: String?
    let ambiguous: Bool
    let ambiguityReason: String?
    let authorities: [Authority]

    /// Key of the subject track the motion belongs to. Filled in when the bank loads.
    var trackKey: String = ""

    private enum CodingKeys: String, CodingKey {
        case id, title, difficulty, party, flavor, explanation, citation, correctRuling, ruling,
             consequence, repEffect, legacyTitles, topic, jurisdiction, lastReviewed, ambiguous,
             ambiguityReason, authorities
    }

    var isSplit: Bool { correctRuling == .either }
}

struct Topic: Codable, Hashable, Sendable {
    let key: String
    let label: String
}
