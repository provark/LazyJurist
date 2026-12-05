import Foundation

enum GameMode: String, Codable, Sendable {
    case study
    case challenge
}

/// What happened on a single ruling.
struct RulingResult: Codable, Hashable, Sendable {
    let direction: Ruling
    let isCorrect: Bool
    let split: Bool
    /// Overtime points deducted from an award or added to a loss.
    let penalty: Int
    /// Actual reputation change after clamping to 0...100.
    let delta: Int
    /// Reputation change before clamping.
    let earnedDelta: Int
    let elapsed: Double

    var outcome: Outcome {
        split ? .split : isCorrect ? .correct : .wrong
    }
}

enum Outcome: String, Codable, Sendable {
    case correct
    case wrong
    case split
}

/// Scoreboard for one docket.
struct GameState: Hashable, Sendable {
    var rep = 50
    /// Positive for consecutive correct rulings, negative for consecutive wrong ones.
    var streak = 0
    var authority = false
    var warning = false
    var correct = 0
    var wrong = 0
    var splits = 0
    var removed = false
    var result: RulingResult?
}

/// Pure game rules, ported from the web game's `core.js`.
enum GameRules {
    /// Interleaves easy, medium, hard, and split motions so a deck spans difficulties.
    static func weave<R: RandomNumberGenerator>(_ items: [Motion], using random: inout R) -> [Motion] {
        var buckets: [[Motion]] = ["easy", "medium", "hard", "split"].map { bucket in
            items.filter { ($0.ambiguous ? "split" : $0.difficulty.rawValue) == bucket }.shuffled(using: &random)
        }
        var result: [Motion] = []
        while buckets.contains(where: { !$0.isEmpty }) {
            for index in buckets.indices where !buckets[index].isEmpty {
                result.append(buckets[index].removeFirst())
            }
        }
        return result
    }

    /// Picks up to `count` motions, preferring ones the player hasn't seen.
    static func sampleDeck<R: RandomNumberGenerator>(
        from pool: [Motion], seen: Set<String>, count: Int = 10, using random: inout R
    ) -> [Motion] {
        let fresh = weave(pool.filter { !seen.contains($0.id) }, using: &random)
        let repeats = weave(pool.filter { seen.contains($0.id) }, using: &random)
        // Coverage has priority over difficulty quotas; shuffle the selected set
        // so neither difficulty nor answer order becomes a predictable cue.
        return Array((fresh + repeats).prefix(count)).shuffled(using: &random)
    }

    static func sampleDeck(from pool: [Motion], seen: Set<String>, count: Int = 10) -> [Motion] {
        var random = SystemRandomNumberGenerator()
        return sampleDeck(from: pool, seen: seen, count: count, using: &random)
    }

    static func score(
        _ state: GameState, motion: Motion, direction: Ruling, elapsed: Double, mode: GameMode
    ) -> GameState {
        let split = motion.isSplit
        let isCorrect = !split && direction.rawValue == motion.correctRuling.rawValue
        let limit = Double(motion.difficulty.timeLimit)
        let penalty = mode == .challenge ? Int((max(0, elapsed - limit) / 2).rounded(.down)) : 0

        var next = state
        if !split {
            next.streak = isCorrect ? max(0, state.streak) + 1 : min(0, state.streak) - 1
            next.authority = isCorrect && next.streak >= 3
            next.warning = !isCorrect && next.streak <= -3
        }

        var delta = motion.repEffect[direction]
        // Judicial Authority halves the base loss (rounding toward zero, like Math.ceil on negatives).
        if state.authority && delta < 0 && !split {
            delta = Int((Double(delta) / 2).rounded(.up))
        }
        if !split {
            delta = isCorrect ? max(0, delta - penalty) : delta - penalty
        }
        next.rep = min(100, max(0, state.rep + delta))
        if isCorrect { next.correct += 1 }
        if !isCorrect && !split { next.wrong += 1 }
        if split { next.splits += 1 }
        next.removed = mode == .challenge && (next.rep <= 0 || (state.warning && !isCorrect && !split))
        next.result = RulingResult(
            direction: direction, isCorrect: isCorrect, split: split, penalty: penalty,
            delta: next.rep - state.rep, earnedDelta: delta, elapsed: elapsed
        )
        return next
    }

    /// Accuracy text ignoring splits, e.g. "80%", or "—" before any ruling.
    static func accuracy(correct: Int, wrong: Int) -> String {
        guard correct + wrong > 0 else { return "—" }
        return "\(Int((100 * Double(correct) / Double(correct + wrong)).rounded()))%"
    }
}
