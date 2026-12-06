import SwiftUI

/// First-run rules summary, also available from the HELP button.
struct HelpView: View {
    @Environment(\.dismiss) private var dismiss

    private let rules: [(String, String)] = [
        ("RULE", "Swipe left to DENY, right to GRANT. Keyboard: ← and →."),
        ("STUDY", "Untimed practice. Mistakes never end your docket early."),
        ("CHALLENGE", "45/55/65 seconds by difficulty. Every 2 overtime seconds reduces your award or adds 1 point to a loss. Correct answers cannot lose reputation."),
        ("STREAK", "3 correct in a row earns JUDICIAL AUTHORITY — base reputation loss is halved in Challenge mode."),
        ("WARNING", "3 wrong in a row triggers a BAR ASSOC. WARNING. One more wrong removes you in Challenge mode. Any correct answer breaks the wrong streak."),
        ("SPLIT", "Some motions are genuinely contested. Either ruling is defensible; splits are tracked separately from accuracy and do not change your streak."),
        ("REP", "Challenge reputation starts at 50. Hit 0 and you're off the bench. Study mode always lets you continue."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("// THE BENCH //")
                    .juristFont(.display)
                    .foregroundStyle(Palette.green)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                Text("You are the judge. Choose a subject and decide up to ten motions.")
                    .juristFont(.body)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                ForEach(rules, id: \.0) { title, detail in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .juristFont(.label)
                            .foregroundStyle(Palette.yellow)
                        Text(detail)
                            .juristFont(.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                Button("TAKE THE BENCH") { dismiss() }
                    .buttonStyle(OutlineButtonStyle(color: Palette.green, filled: true, expands: true))
                    .keyboardShortcut(.defaultAction)
                    .padding(.top, 8)
            }
            .padding(24)
        }
        .foregroundStyle(Palette.text)
        .background(Palette.background)
        .presentationDetents([.large])
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 560, minHeight: 560)
        #endif
    }
}
