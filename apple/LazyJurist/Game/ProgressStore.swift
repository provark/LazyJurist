import Foundation
import Observation

/// Minimal key-value storage so progress can be tested without touching `UserDefaults`.
protocol KeyValueStore: AnyObject {
    func data(forKey key: String) -> Data?
    func set(_ value: Any?, forKey key: String)
}

extension UserDefaults: KeyValueStore {}

/// In-memory store for tests and previews.
final class MemoryStore: KeyValueStore {
    private var values: [String: Any] = [:]

    func data(forKey key: String) -> Data? { values[key] as? Data }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
}

/// Lifetime record for one motion.
struct MotionStats: Codable, Hashable, Sendable {
    var seen = false
    var correct = 0
    var wrong = 0
    var splits = 0
    var lastAttempt: Date?
    var lastOutcome: Outcome?
}

struct ProgressSummary: Hashable, Sendable {
    var seen = 0
    var correct = 0
    var wrong = 0
    var splits = 0
    var missed = 0
}

/// Lifetime coverage and accuracy per motion, persisted between launches.
@Observable
final class ProgressStore {
    static let storageKey = "lazyjurist.progress.v1"

    @ObservationIgnored private let store: KeyValueStore
    private var stats: [String: MotionStats]

    init(store: KeyValueStore) {
        self.store = store
        // Corrupt data must never block play; start fresh instead.
        if let data = store.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([String: MotionStats].self, from: data) {
            stats = saved
        } else {
            stats = [:]
        }
    }

    func stats(for id: String) -> MotionStats {
        stats[id] ?? MotionStats()
    }

    var seenIDs: Set<String> {
        Set(stats.filter { $0.value.seen }.keys)
    }

    /// Motions whose most recent ruling was wrong.
    func missed(in pool: [Motion]) -> [Motion] {
        pool.filter { stats[$0.id]?.lastOutcome == .wrong }
    }

    func summary(of pool: [Motion]) -> ProgressSummary {
        pool.reduce(into: ProgressSummary()) { summary, motion in
            let entry = stats(for: motion.id)
            summary.seen += entry.seen ? 1 : 0
            summary.correct += entry.correct
            summary.wrong += entry.wrong
            summary.splits += entry.splits
            summary.missed += entry.lastOutcome == .wrong ? 1 : 0
        }
    }

    func record(_ motion: Motion, outcome: Outcome, date: Date = .now) {
        var entry = stats(for: motion.id)
        entry.seen = true
        entry.lastAttempt = date
        entry.lastOutcome = outcome
        switch outcome {
        case .correct: entry.correct += 1
        case .wrong: entry.wrong += 1
        case .split: entry.splits += 1
        }
        stats[motion.id] = entry
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(stats) {
            store.set(data, forKey: Self.storageKey)
        }
    }
}
