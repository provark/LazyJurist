import Foundation

/// A practice area shown on the selector. `mixed` draws from every subject track.
struct Track: Identifiable, Hashable, Sendable {
    let key: String
    let number: String
    let name: String
    let summary: String

    var id: String { key }
    var isMixed: Bool { key == Track.mixedKey }

    static let mixedKey = "mixed"

    /// Display order and copy, matching the website's selector.
    static let all: [Track] = [
        Track(key: "evidence", number: "TRACK 01", name: "EVIDENCE",
              summary: "Admissibility, hearsay, authentication, impeachment, and privilege under the Federal Rules of Evidence."),
        Track(key: "crimPro", number: "TRACK 02", name: "CRIMINAL PROCEDURE",
              summary: "Fourth, Fifth, and Sixth Amendment motions from stop and frisk through plea and trial."),
        Track(key: "civPro", number: "TRACK 03", name: "CIVIL PROCEDURE",
              summary: "Pleading, jurisdiction, Erie, joinder, class actions, and judgment as a matter of law under the Federal Rules."),
        Track(key: "conLaw", number: "TRACK 04", name: "CONSTITUTIONAL LAW",
              summary: "Speech, religion, equal protection, due process, takings, commerce, and state action."),
        Track(key: "recentScotus", number: "TRACK 05", name: "RECENT SUPREME COURT",
              summary: "Roberts Court doctrine shifts: agency power, speech and religion, guns, equality, elections, federal courts, and separation of powers."),
        Track(key: mixedKey, number: "MIXED DOCKET · ALL TRACKS", name: "RANDOM DAY ON THE BENCH",
              summary: "Ten motions sampled across the full bank. Practice switching between legal subjects."),
    ]

    static func named(_ key: String) -> Track? {
        all.first { $0.key == key }
    }
}

/// The bundled motion bank, converted from the web game's `data.js` by `Tools/convert_data.py`.
struct MotionBank: Sendable {
    let motions: [Motion]
    let topics: [String: [Topic]]
    private let byID: [String: Motion]

    init(motions: [Motion], topics: [String: [Topic]]) {
        self.motions = motions
        self.topics = topics
        self.byID = Dictionary(motions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func motion(id: String) -> Motion? {
        byID[id]
    }

    /// Motions in a track (or every track for the mixed docket), optionally narrowed to one topic.
    func pool(track key: String, topic: String? = nil) -> [Motion] {
        motions.filter { (key == Track.mixedKey || $0.trackKey == key) && (topic == nil || $0.topic == topic) }
    }

    func topicLabel(track key: String, topic: String?) -> String? {
        guard let topic else { return nil }
        return topics[key]?.first { $0.key == topic }?.label
    }
}

extension MotionBank {
    private struct File: Decodable {
        struct TrackData: Decodable {
            let key: String
            let motions: [Motion]
        }
        let tracks: [TrackData]
        let topics: [String: [Topic]]
    }

    init(data: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: data)
        let motions = file.tracks
            .filter { $0.key != Track.mixedKey }
            .flatMap { track in
                track.motions.map { motion in
                    var motion = motion
                    motion.trackKey = track.key
                    return motion
                }
            }
        self.init(motions: motions, topics: file.topics)
    }

    /// Loads `motions.json` from the app bundle. The file ships with the app, so failure is a build error.
    static func bundled() -> MotionBank {
        guard let url = Bundle.main.url(forResource: "motions", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let bank = try? MotionBank(data: data) else {
            assertionFailure("motions.json is missing or invalid")
            return MotionBank(motions: [], topics: [:])
        }
        return bank
    }
}
