import SwiftUI

/// Every ruling from the last docket with the record, explanation, and saved notes.
struct ReviewView: View {
    @Environment(GameModel.self) private var model
    let fromMenu: Bool

    var body: some View {
        ScrollView {
            if let session = model.lastSession {
                let entries = session.history.compactMap { entry in
                    model.bank.motion(id: entry.id).map { (entry, $0) }
                }
                let correct = session.history.filter { $0.result.outcome == .correct }.count
                let wrong = session.history.filter { $0.result.outcome == .wrong }.count
                let splits = session.history.count - correct - wrong

                LazyVStack(spacing: 16) {
                    VStack(spacing: 8) {
                        Text("// REVIEW DOCKET //")
                            .juristFont(.display)
                            .foregroundStyle(Palette.green)
                            .accessibilityAddTraits(.isHeader)
                        Text("\(session.label) · \(session.mode == .challenge ? "Challenge" : "Study") · \(session.history.count) decided · \(correct) correct · \(wrong) missed · \(splits) split · Accuracy \(GameRules.accuracy(correct: correct, wrong: wrong))")
                            .juristFont(.label)
                            .foregroundStyle(Palette.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 16)

                    ForEach(Array(entries.enumerated()), id: \.offset) { index, item in
                        ReviewItem(number: index + 1, entry: item.0, motion: item.1)
                    }

                    HStack(spacing: 12) {
                        if !fromMenu {
                            Button("◀ BACK TO RESULTS") { model.closeReview() }
                                .buttonStyle(OutlineButtonStyle(color: Palette.green, filled: true))
                        }
                        Button("CHANGE TRACK") { model.goToMenu() }
                            .buttonStyle(OutlineButtonStyle())
                    }
                    .padding(.bottom, 24)
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct ReviewItem: View {
    @Environment(GameModel.self) private var model
    let number: Int
    let entry: HistoryEntry
    let motion: Motion

    var body: some View {
        let outcome = entry.result.outcome
        let color = Palette.color(for: outcome)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("CASE \(number)")
                    .foregroundStyle(Palette.secondaryText)
                Spacer()
                Text(outcome == .split ? "SPLIT" : outcome == .correct ? "CORRECT" : "MISSED")
                    .foregroundStyle(color)
            }
            .juristFont(.label)
            Text(motion.title)
                .juristFont(.heading)
                .fixedSize(horizontal: false, vertical: true)
            Text("You: \(entry.result.direction.rawValue.uppercased()) · Answer: \(motion.correctRuling.rawValue.uppercased())")
                .juristFont(.label)
            DisclosureGroup("Original record and ruling options") {
                VStack(alignment: .leading, spacing: 8) {
                    Text(motion.flavor)
                    Text("DENY: ").bold() + Text(motion.ruling.deny)
                    Text("GRANT: ").bold() + Text(motion.ruling.grant)
                }
                .juristFont(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
            }
            .juristFont(.label)
            ExplanationView(motion: motion)
            if !entry.note.isEmpty {
                (Text("Your reasoning: ").bold() + Text(entry.note))
                    .juristFont(.body)
                    .foregroundStyle(Palette.yellow)
            }
            Button("⚑ FLAG THIS MOTION") { model.feedbackMotion = motion }
                .buttonStyle(OutlineButtonStyle(color: Palette.secondaryText))
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(color)
    }
}
