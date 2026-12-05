import SwiftUI

/// Outcome of the latest ruling, the explanation, and an optional reasoning note.
struct ResultPanel: View {
    @Environment(GameModel.self) private var model
    let motion: Motion
    let result: RulingResult
    @State private var note = ""
    @State private var showingNote = false
    @AccessibilityFocusState private var headingFocused: Bool

    var body: some View {
        let color = Palette.color(for: result.outcome)

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(status)
                    .juristFont(.heading)
                    .foregroundStyle(color)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($headingFocused)
                Spacer()
                if model.mode == .challenge {
                    Text("\(result.delta > 0 ? "+" : "")\(result.delta) REP")
                        .juristFont(.label)
                        .foregroundStyle(color)
                }
            }
            Text("You ruled: \(result.direction.rawValue.uppercased()) · \(motion.ruling[result.direction])")
                .juristFont(.label)
            Text(motion.consequence[result.direction])
                .juristFont(.body)
            ExplanationView(motion: motion)

            if result.split {
                Text("Split decisions are tracked separately and do not affect accuracy or streaks.")
                    .juristFont(.caption)
                    .foregroundStyle(Palette.secondaryText)
            }
            if result.penalty > 0 && !result.split {
                Text("Overtime: \(result.penalty) points deducted from the award or added to the loss. A correct answer cannot lose reputation.")
                    .juristFont(.caption)
                    .foregroundStyle(Palette.secondaryText)
            }

            DisclosureGroup(isExpanded: $showingNote) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Which fact drove your ruling? Compare it with the rule above before moving on.")
                        .juristFont(.caption)
                        .foregroundStyle(Palette.secondaryText)
                    TextField("Your note (saved with this docket)", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: note) { _, value in model.setNote(value) }
                }
                .padding(.top, 6)
            } label: {
                Text("Check your reasoning")
                    .foregroundStyle(Palette.green)
            }
            .juristFont(.label)

            Button("⚑ FLAG THIS MOTION") { model.feedbackMotion = motion }
                .buttonStyle(OutlineButtonStyle(color: Palette.secondaryText))
        }
        .panel(color)
        .onAppear { headingFocused = true }
    }

    private var status: String {
        if result.split { return "SPLIT · EITHER RULING DEFENSIBLE" }
        let answer = motion.correctRuling.rawValue.uppercased()
        return result.isCorrect ? "CORRECT · \(answer)" : "MISSED · SHOULD BE \(answer)"
    }
}

/// Why the motion comes out the way it does, with citation and source links.
struct ExplanationView: View {
    let motion: Motion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            (Text("Why: ").bold() + Text(motion.explanation))
                .juristFont(.body)
            Text("Ref: \(motion.citation)")
                .juristFont(.caption)
                .foregroundStyle(Palette.secondaryText)
            FlowLayout(spacing: 12) {
                ForEach(motion.authorities, id: \.self) { authority in
                    Link("\(authority.label) ↗", destination: authority.url)
                        .juristFont(.caption)
                }
            }
            Text("\(motion.jurisdiction) · \(motion.lastReviewed.map { "Card reviewed \($0)" } ?? "Substantive review pending")")
                .juristFont(.caption)
                .foregroundStyle(Palette.secondaryText)
        }
    }
}

/// End-of-docket summary shown over the game screen.
struct ResultsOverlay: View {
    @Environment(GameModel.self) private var model

    var body: some View {
        let state = model.state
        let removed = state.removed
        let reason = removed ? (state.rep <= 0 ? " · Reputation reached zero." : " · Removal after consecutive wrong rulings.") : "."

        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 16) {
                    Text(removed ? "REMOVED FROM THE BENCH" : model.mode == .study ? "STUDY DOCKET COMPLETE" : "DOCKET CLEARED")
                        .juristFont(.display)
                        .foregroundStyle(removed ? Palette.red : Palette.green)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(model.sessionLabel) · \(model.history.count) of \(model.deck.count) motions decided\(reason)")
                        .juristFont(.body)
                        .multilineTextAlignment(.center)
                    Text("\(state.correct) correct · \(state.wrong) missed · \(state.splits) split · Accuracy \(GameRules.accuracy(correct: state.correct, wrong: state.wrong))")
                        .juristFont(.label)
                        .foregroundStyle(Palette.yellow)
                        .multilineTextAlignment(.center)
                    VStack(spacing: 10) {
                        Button(model.missedOnly ? "PRACTICE REMAINING MISSES" : "PLAY AGAIN") { model.restart() }
                            .buttonStyle(OutlineButtonStyle(color: Palette.green, filled: true, expands: true))
                            .keyboardShortcut(.defaultAction)
                        Button("REVIEW DOCKET") { model.showReview(fromMenu: false) }
                            .buttonStyle(OutlineButtonStyle(expands: true))
                        Button("CHANGE TRACK") { model.goToMenu() }
                            .buttonStyle(OutlineButtonStyle(expands: true))
                            .keyboardShortcut(.cancelAction)
                    }
                    .frame(maxWidth: 360)
                }
                .padding(24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Palette.background.opacity(0.97).ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
    }
}
