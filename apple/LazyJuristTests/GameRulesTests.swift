import Foundation
import Testing
@testable import LazyJurist

/// Ported from the web game's `tests/core.test.cjs`.
struct GameRulesTests {
    let bank = MotionBank.bundled()
    var motions: [Motion] { bank.motions }

    /// Deterministic generator so deck tests are repeatable.
    struct SeededGenerator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }
    }

    @Test func allMotionsHaveUniqueIDsValidMetadataAndScoring() throws {
        // Counts are not pinned so adding motions needs no test edits.
        for track in Track.all where !track.isMixed {
            #expect(bank.pool(track: track.key).count >= 10, "\(track.key)")
        }
        #expect(Set(motions.map(\.id)).count == motions.count)
        for m in motions {
            #expect(m.id.wholeMatch(of: /[A-Za-z]+-\d{3}/) != nil && m.id.hasPrefix("\(m.trackKey)-"), "\(m.id)")
            for value in [m.id, m.title, m.flavor, m.explanation, m.citation, m.party, m.jurisdiction] {
                #expect(!value.isEmpty, "\(m.id)")
            }
            #expect(bank.topics[m.trackKey]?.contains { $0.key == m.topic } == true, "\(m.id)")
            #expect(m.ambiguous == m.isSplit, "\(m.id)")
            if m.ambiguous { #expect(m.ambiguityReason?.isEmpty == false, "\(m.id)") }
            #expect(!m.legacyTitles.isEmpty)
            #expect(!m.authorities.isEmpty, "\(m.id)")
            for authority in m.authorities {
                #expect(authority.url.scheme == "https", "\(m.id)")
                // Cornell serves amendments at /constitution/first_amendment; /constitution/amendment1 is a 404.
                #expect(authority.url.path().firstMatch(of: /\/constitution\/amendment\d/) == nil, "\(m.id)")
            }
            for ruling in Ruling.allCases {
                #expect(!m.ruling[ruling].isEmpty && !m.consequence[ruling].isEmpty)
                let expected = m.ambiguous || ruling.rawValue == m.correctRuling.rawValue ? 1 : -1
                #expect(m.repEffect[ruling].signum() == expected, "\(m.id)")
            }
        }
    }

    @Test func unseenCardsTakePriorityEvenWhenADifficultyIsExhausted() {
        let pool = bank.pool(track: "evidence")
        let seen = Set(pool.filter { $0.difficulty == .easy }.map(\.id))
        var random = SeededGenerator(state: 37)
        let deck = GameRules.sampleDeck(from: pool, seen: seen, using: &random)
        #expect(deck.count == 10)
        #expect(deck.allSatisfy { !seen.contains($0.id) })
    }

    @Test func mixedDecksAreUniqueAndUseRemainingUnseenCardsFirst() {
        let unseen = Array(motions.prefix(4))
        let seen = Set(motions.dropFirst(4).map(\.id))
        var random = SeededGenerator(state: 37)
        let deck = GameRules.sampleDeck(from: motions, seen: seen, using: &random)
        #expect(Set(deck.map(\.id)).count == 10)
        for m in unseen { #expect(deck.contains { $0.id == m.id }) }
    }

    @Test(arguments: [0, 1, 2, 7])
    func shortPoolsProduceTheirActualLength(count: Int) {
        #expect(GameRules.sampleDeck(from: Array(motions.prefix(count)), seen: []).count == count)
    }

    @Test func aLateCorrectRulingBreaksAWrongStreakAndClearsTheWarning() throws {
        let m = try #require(motions.first { !$0.ambiguous })
        let correct = try #require(Ruling(rawValue: m.correctRuling.rawValue))
        let wrong: Ruling = correct == .grant ? .deny : .grant
        let r = GameRules.score(GameState(streak: -3, warning: true), motion: m, direction: correct, elapsed: 100, mode: .challenge)
        #expect(r.streak == 1)
        #expect(!r.warning)
        #expect(!r.removed)
        let next = GameRules.score(r, motion: m, direction: wrong, elapsed: 0, mode: .challenge)
        #expect(next.streak == -1)
        #expect(!next.warning)
    }

    @Test func fourthConsecutiveWrongRemovesChallengePlayerDespitePositiveRep() throws {
        let m = try #require(motions.first { !$0.ambiguous })
        let wrong: Ruling = m.correctRuling == .grant ? .deny : .grant
        let r = GameRules.score(GameState(rep: 100, streak: -3, warning: true), motion: m, direction: wrong, elapsed: 0, mode: .challenge)
        #expect(r.rep > 0)
        #expect(r.removed)
    }

    @Test func studyModeHasNoTimePenaltyOrEarlyRemoval() throws {
        let m = try #require(motions.first { !$0.ambiguous })
        let wrong: Ruling = m.correctRuling == .grant ? .deny : .grant
        let r = GameRules.score(GameState(rep: 1, streak: -3, warning: true), motion: m, direction: wrong, elapsed: 5000, mode: .study)
        #expect(r.rep == 0)
        #expect(!r.removed)
        #expect(r.result?.penalty == 0)
    }

    @Test func splitRulingsStaySeparateFromAccuracyStreaksAndMissedQueue() throws {
        let m = try #require(motions.first { $0.ambiguous })
        let r = GameRules.score(GameState(streak: -3, warning: true), motion: m, direction: .grant, elapsed: 5000, mode: .challenge)
        #expect(r.splits == 1)
        #expect(r.correct == 0)
        #expect(r.wrong == 0)
        #expect(r.streak == -3)
        #expect(!r.removed)
        let progress = ProgressStore(store: MemoryStore())
        progress.record(m, outcome: try #require(r.result).outcome)
        #expect(progress.missed(in: motions).isEmpty)
    }

    @Test func authorityHalvesBaseLossAndOvertimeAddsSeparately() throws {
        let m = try #require(motions.first { !$0.ambiguous })
        let wrong: Ruling = m.correctRuling == .grant ? .deny : .grant
        let correct = try #require(Ruling(rawValue: m.correctRuling.rawValue))
        let r = GameRules.score(GameState(authority: true), motion: m, direction: wrong,
                                elapsed: Double(m.difficulty.timeLimit + 4), mode: .challenge)
        #expect(r.result?.earnedDelta == Int((Double(m.repEffect[wrong]) / 2).rounded(.up)) - 2)
        let good = GameRules.score(GameState(), motion: m, direction: correct, elapsed: 5000, mode: .challenge)
        #expect(good.rep == 50)
    }

    /// Within one, overall and per difficulty, so a single new card never breaks the build.
    @Test func recentSupremeCourtAnswersStayBalanced() {
        func gap(_ motions: [Motion]) -> Int {
            abs(motions.filter { $0.correctRuling == .grant }.count - motions.filter { $0.correctRuling == .deny }.count)
        }
        let pool = bank.pool(track: "recentScotus")
        #expect(gap(pool) <= 1)
        for difficulty in Difficulty.allCases {
            #expect(gap(pool.filter { $0.difficulty == difficulty }) <= 1, "\(difficulty)")
        }
    }

    @Test func accuracyIgnoresSplitsAndHandlesNoRulings() {
        #expect(GameRules.accuracy(correct: 0, wrong: 0) == "—")
        #expect(GameRules.accuracy(correct: 2, wrong: 1) == "67%")
    }
}

struct ProgressStoreTests {
    let motions = MotionBank.bundled().motions

    @Test func missedPracticePersistsAndResolvesOnALaterCorrectRuling() {
        let store = MemoryStore()
        let progress = ProgressStore(store: store)
        let m = motions[0]
        progress.record(m, outcome: .wrong)
        #expect(ProgressStore(store: store).missed(in: motions).count == 1)
        progress.record(m, outcome: .correct)
        #expect(progress.missed(in: motions).isEmpty)
        #expect(progress.stats(for: m.id).wrong == 1)
        #expect(progress.stats(for: m.id).correct == 1)
    }

    @Test func corruptStorageNeverStopsPlay() {
        let store = MemoryStore()
        store.set(Data("{\"evidence-001\":{\"correct\":\"x\"}}".utf8), forKey: ProgressStore.storageKey)
        let progress = ProgressStore(store: store)
        #expect(progress.stats(for: "evidence-001").correct == 0)
        progress.record(motions[0], outcome: .wrong)
        #expect(progress.missed(in: motions).count == 1)
    }

    @Test func summaryCountsSeenAccuracyAndMisses() {
        let progress = ProgressStore(store: MemoryStore())
        progress.record(motions[0], outcome: .correct)
        progress.record(motions[1], outcome: .wrong)
        progress.record(motions[2], outcome: .split)
        let summary = progress.summary(of: motions)
        #expect(summary == ProgressSummary(seen: 3, correct: 1, wrong: 1, splits: 1, missed: 1))
        #expect(progress.seenIDs.count == 3)
    }
}
