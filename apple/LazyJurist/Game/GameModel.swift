import Foundation
import Observation

/// One decided motion in a docket, saved so the docket can be reviewed after relaunch.
struct HistoryEntry: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let result: RulingResult
    var note = ""
}

/// The most recent docket, persisted for "Review last docket".
struct SavedSession: Codable, Sendable {
    let track: String
    let label: String
    let mode: GameMode
    let complete: Bool
    let total: Int
    let history: [HistoryEntry]
    let date: Date
}

enum Screen: Equatable {
    case menu
    case game
    case review(fromMenu: Bool)
}

enum Phase: Equatable {
    case answering
    case result
    case complete
}

/// Reasons the Challenge clock can be paused. The clock runs only when none apply.
enum PauseReason: Hashable {
    case help
    case feedback
    case background
}

/// App-wide game state: navigation, the current docket, the timer, and saved preferences.
@MainActor
@Observable
final class GameModel {
    let bank: MotionBank
    let progress: ProgressStore

    // MARK: Preferences

    var mode: GameMode {
        didSet { defaults.set(mode.rawValue, forKey: Keys.mode) }
    }
    var soundOn: Bool {
        didSet { defaults.set(soundOn, forKey: Keys.sound) }
    }
    /// Readable uses the system font with Dynamic Type; Classic uses the pixel fonts.
    var readableTheme: Bool {
        didSet { defaults.set(readableTheme, forKey: Keys.readableTheme) }
    }

    // MARK: Navigation and presentation

    private(set) var screen: Screen = .menu
    var showingHelp = false {
        didSet { setPaused(showingHelp, for: .help) }
    }
    /// Motion being flagged in the feedback sheet.
    var feedbackMotion: Motion? {
        didSet { setPaused(feedbackMotion != nil, for: .feedback) }
    }
    private(set) var showingResults = false
    /// Short status for VoiceOver and the menu, e.g. "No missed motions in this track yet."
    var notice: String?

    // MARK: Docket

    private(set) var trackKey = "evidence"
    private(set) var topic: String?
    private(set) var missedOnly = false
    private(set) var deck: [Motion] = []
    private(set) var currentIndex = 0
    private(set) var phase: Phase = .answering
    private(set) var state = GameState()
    private(set) var history: [HistoryEntry] = []
    private(set) var lastSession: SavedSession?

    // MARK: Timer

    private var cardStart = Date.now
    private var pausedAt: Date?
    private var pauseReasons: Set<PauseReason> = []
    /// Refreshed several times a second while the Challenge clock runs.
    private(set) var now = Date.now
    private var timerTask: Task<Void, Never>?
    private var lastTickSecond = -1

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let sound = SoundPlayer()

    private enum Keys {
        static let mode = "lazyjurist.mode"
        static let sound = "lazyjurist.sound"
        static let readableTheme = "lazyjurist.readableTheme"
        static let introSeen = "lazyjurist.introSeen"
        static let lastSession = "lazyjurist.lastSession"
    }

    init(bank: MotionBank = .bundled(), defaults: UserDefaults = .standard) {
        self.bank = bank
        self.defaults = defaults
        self.progress = ProgressStore(store: defaults)
        mode = GameMode(rawValue: defaults.string(forKey: Keys.mode) ?? "") ?? .study
        soundOn = defaults.object(forKey: Keys.sound) as? Bool ?? true
        readableTheme = defaults.object(forKey: Keys.readableTheme) as? Bool ?? true
        if let data = defaults.data(forKey: Keys.lastSession),
           let saved = try? JSONDecoder().decode(SavedSession.self, from: data) {
            let history = saved.history.filter { bank.motion(id: $0.id) != nil }
            if !history.isEmpty {
                lastSession = SavedSession(track: saved.track, label: saved.label, mode: saved.mode,
                                           complete: saved.complete, total: saved.total,
                                           history: history, date: saved.date)
            }
        }
        showingHelp = !defaults.bool(forKey: Keys.introSeen)
    }

    // MARK: Derived values

    var currentMotion: Motion? {
        deck.indices.contains(currentIndex) ? deck[currentIndex] : nil
    }

    var sessionLabel: String {
        [Track.named(trackKey)?.name,
         bank.topicLabel(track: trackKey, topic: topic),
         missedOnly ? "MISSED MOTIONS" : nil]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    var isPaused: Bool { pausedAt != nil }

    var elapsed: TimeInterval {
        max(0, (pausedAt ?? now).timeIntervalSince(cardStart))
    }

    /// Seconds left before overtime; negative once in overtime.
    var remaining: TimeInterval {
        Double(currentMotion?.difficulty.timeLimit ?? 55) - elapsed
    }

    var isLastMotion: Bool {
        state.removed || currentIndex + 1 >= deck.count
    }

    // MARK: Menu actions

    func dismissHelp() {
        showingHelp = false
        defaults.set(true, forKey: Keys.introSeen)
    }

    func start(track key: String, topic: String? = nil, missedOnly: Bool = false) {
        let pool = bank.pool(track: key, topic: topic)
        if missedOnly && progress.missed(in: pool).isEmpty {
            notice = "No missed motions in this track yet."
            return
        }
        trackKey = key
        self.topic = topic
        self.missedOnly = missedOnly
        restart()
    }

    /// Deals a fresh docket for the current track settings.
    func restart() {
        var pool = bank.pool(track: trackKey, topic: topic)
        if missedOnly { pool = progress.missed(in: pool) }
        guard !pool.isEmpty else {
            goToMenu()
            notice = "All missed motions in this docket have been resolved."
            return
        }
        deck = GameRules.sampleDeck(from: pool, seen: progress.seenIDs)
        currentIndex = 0
        state = GameState()
        history = []
        showingResults = false
        notice = nil
        screen = .game
        beginCard()
    }

    func goToMenu() {
        stopTimer()
        pausedAt = nil
        showingResults = false
        screen = .menu
    }

    // MARK: Game actions

    func rule(_ direction: Ruling) {
        guard screen == .game, phase == .answering, !isPaused, let motion = currentMotion else { return }
        let elapsed = elapsed
        stopTimer()
        state = GameRules.score(state, motion: motion, direction: direction, elapsed: elapsed, mode: mode)
        guard let result = state.result else { return }
        phase = .result
        progress.record(motion, outcome: result.outcome)
        history.append(HistoryEntry(id: motion.id, result: result))
        saveSession(complete: false)
        if soundOn { sound.playGavel(result.outcome) }
    }

    /// Updates the reflection note on the most recent ruling.
    func setNote(_ note: String) {
        guard !history.isEmpty else { return }
        history[history.count - 1].note = String(note.prefix(2000))
        saveSession(complete: false)
    }

    func advance() {
        guard phase == .result, history.count == currentIndex + 1 else { return }
        currentIndex += 1
        if state.removed || currentIndex >= deck.count {
            endGame()
        } else {
            beginCard()
        }
    }

    func showReview(fromMenu: Bool) {
        guard lastSession != nil else { return }
        stopTimer()
        showingResults = false
        screen = .review(fromMenu: fromMenu)
    }

    /// Returns from the review screen to the results overlay it was opened from.
    func closeReview() {
        if case .review(fromMenu: false) = screen {
            screen = .game
            showingResults = true
        } else {
            goToMenu()
        }
    }

    // MARK: Pausing

    func setPaused(_ paused: Bool, for reason: PauseReason) {
        if paused { pauseReasons.insert(reason) } else { pauseReasons.remove(reason) }
        if !pauseReasons.isEmpty {
            guard pausedAt == nil, screen == .game, phase == .answering else { return }
            pausedAt = .now
            stopTimer()
        } else if let pausedAt {
            cardStart += Date.now.timeIntervalSince(pausedAt)
            self.pausedAt = nil
            now = .now
            startTimerIfNeeded()
        }
    }

    // MARK: Private

    private func beginCard() {
        phase = .answering
        cardStart = .now
        now = .now
        pausedAt = nil
        lastTickSecond = -1
        stopTimer()
        if !pauseReasons.isEmpty { pausedAt = .now }
        startTimerIfNeeded()
    }

    private func startTimerIfNeeded() {
        guard mode == .challenge, phase == .answering, pausedAt == nil, timerTask == nil else { return }
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    private func tick() {
        now = .now
        let seconds = Int(remaining.rounded(.up))
        if seconds > 0, seconds <= 10, seconds != lastTickSecond {
            lastTickSecond = seconds
            if soundOn { sound.playTick() }
        }
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
    }

    private func endGame() {
        phase = .complete
        stopTimer()
        saveSession(complete: true)
        showingResults = true
    }

    private func saveSession(complete: Bool) {
        let session = SavedSession(track: trackKey, label: sessionLabel, mode: mode, complete: complete,
                                   total: deck.count, history: history, date: .now)
        lastSession = session
        if let data = try? JSONEncoder().encode(session) {
            defaults.set(data, forKey: Keys.lastSession)
        }
    }
}
