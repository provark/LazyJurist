import SwiftUI

/// Practice-area selector, mode picker, and preferences.
struct MenuView: View {
    @Environment(GameModel.self) private var model

    var body: some View {
        @Bindable var model = model

        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    // The brand logo already contains the // LAZYJURIST // wordmark.
                    Image(.logo)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 280)
                        .shadow(color: Palette.green.opacity(model.readableTheme ? 0 : 0.45), radius: 6)
                        .accessibilityLabel("LazyJurist")
                        .accessibilityAddTraits(.isHeader)
                    Text("SELECT PRACTICE AREA")
                        .juristFont(.label)
                        .foregroundStyle(Palette.dimGreen)
                }
                .padding(.top, 24)

                VStack(spacing: 10) {
                    Picker("Game mode", selection: $model.mode) {
                        Text("Study").tag(GameMode.study)
                        Text("Challenge").tag(GameMode.challenge)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 360)

                    Text(model.mode == .study
                         ? "Take your time. No timer or early removal. Learn from every ruling."
                         : "45 / 55 / 65 seconds by difficulty. Reputation and warnings can end your docket.")
                        .juristFont(.caption)
                        .foregroundStyle(Palette.secondaryText)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 480)
                        .padding(.horizontal, 8)

                    if model.lastSession != nil {
                        Button("REVIEW LAST DOCKET") { model.showReview(fromMenu: true) }
                            .buttonStyle(OutlineButtonStyle())
                    }
                }

                if let notice = model.notice {
                    Text(notice)
                        .juristFont(.label)
                        .foregroundStyle(Palette.yellow)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 16, alignment: .top)], spacing: 16) {
                    ForEach(Track.all) { track in
                        TrackCardView(track: track)
                    }
                }

                Text("Up to 10 motions per session · topic buttons show docket length and your accuracy · swipe or use ← → keys · built from the Federal Rules of Evidence, Federal Rules of Civil Procedure, and leading Supreme Court cases — some cards simplify close issues for gameplay")
                    .juristFont(.caption)
                    .foregroundStyle(Palette.secondaryText)
                    .multilineTextAlignment(.center)

                HStack(spacing: 12) {
                    Button(model.soundOn ? "SOUND: ON" : "SOUND: OFF") { model.soundOn.toggle() }
                    Button(model.readableTheme ? "THEME: READABLE" : "THEME: CLASSIC") { model.readableTheme.toggle() }
                    Button("HELP") { model.showingHelp = true }
                }
                .buttonStyle(OutlineButtonStyle())

                Text("Cards are intended to reflect controlling authority as of mid-2026. Some close issues are simplified for gameplay. Not legal advice.")
                    .juristFont(.caption)
                    .foregroundStyle(Palette.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 24)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: 1000)
            .frame(maxWidth: .infinity)
        }
    }
}

/// One practice area with lifetime progress, topic chips, and start buttons.
struct TrackCardView: View {
    @Environment(GameModel.self) private var model
    let track: Track

    var body: some View {
        let accent = Palette.accent(for: track.key)
        let pool = model.bank.pool(track: track.key)
        let summary = model.progress.summary(of: pool)
        let deckSize = min(10, pool.count)

        VStack(alignment: .leading, spacing: 10) {
            Text(track.isMixed ? track.number : "\(track.number) · \(pool.count) MOTIONS")
                .juristFont(.caption)
                .foregroundStyle(accent.opacity(0.7))
            Text(track.name)
                .juristFont(.heading)
                .foregroundStyle(accent)
                .accessibilityAddTraits(.isHeader)
            Text(track.summary)
                .juristFont(.caption)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            if !track.isMixed {
                TopicChips(track: track, pool: pool)
            }

            Text("\(summary.seen)/\(pool.count) seen · Accuracy \(GameRules.accuracy(correct: summary.correct, wrong: summary.wrong)) · \(summary.missed) to revisit")
                .juristFont(.caption)
                .foregroundStyle(Palette.dimGreen)

            ViewThatFits(in: .horizontal) {
                HStack { actions(accent: accent, deckSize: deckSize, missed: summary.missed) }
                VStack(alignment: .leading) { actions(accent: accent, deckSize: deckSize, missed: summary.missed) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(accent)
    }

    @ViewBuilder
    private func actions(accent: Color, deckSize: Int, missed: Int) -> some View {
        Button("START \(deckSize) MOTIONS →") { model.start(track: track.key) }
            .buttonStyle(OutlineButtonStyle(color: accent, filled: true))
            .accessibilityLabel("Start \(track.name): \(deckSize) motions")
        Button("PRACTICE MISSED (\(missed))") { model.start(track: track.key, missedOnly: true) }
            .buttonStyle(OutlineButtonStyle(color: accent))
            .disabled(missed == 0)
            .accessibilityLabel("Practice missed \(track.name) motions (\(missed))")
    }
}

/// Buttons that start a docket limited to one topic.
private struct TopicChips: View {
    @Environment(GameModel.self) private var model
    let track: Track
    let pool: [Motion]

    var body: some View {
        let topics = (model.bank.topics[track.key] ?? []).compactMap { topic -> (Topic, [Motion])? in
            let members = pool.filter { $0.topic == topic.key }
            return members.isEmpty ? nil : (topic, members)
        }

        FlowLayout(spacing: 6) {
            ForEach(topics, id: \.0.key) { topic, members in
                let stats = model.progress.summary(of: members)
                let count = min(10, members.count)
                Button {
                    model.start(track: track.key, topic: topic.key)
                } label: {
                    Text("\(topic.label) · \(count) \(count == 1 ? "motion" : "motions") · \(GameRules.accuracy(correct: stats.correct, wrong: stats.wrong))")
                        .juristFont(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .frame(minHeight: 32)
                        .overlay(Rectangle().strokeBorder(Palette.dimGreen, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Palette.secondaryText)
                .help("\(members.count) in bank; \(stats.seen) seen; \(stats.correct) correct, \(stats.wrong) missed, \(stats.splits) split")
            }
        }
    }
}

/// Wraps children onto new lines when they run out of horizontal space.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews: subviews, width: proposal.width ?? .infinity)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(subviews: subviews, width: bounds.width)
        for row in rows {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: bounds.minY + row.y),
                                      proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height))
                x += size.width + spacing
            }
        }
    }

    private struct Row {
        var indices: [Int] = []
        var y: CGFloat = 0
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            if !current.indices.isEmpty && current.width + spacing + size.width > width {
                rows.append(current)
                current = Row(y: current.y + current.height + spacing)
            }
            current.width += (current.indices.isEmpty ? 0 : spacing) + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}
