import SwiftUI

/// The docket in progress: scoreboard, current motion, result, and ruling controls.
struct GameView: View {
    @Environment(GameModel.self) private var model

    var body: some View {
        let accent = Palette.accent(for: model.trackKey)

        VStack(spacing: 0) {
            GameHeader(accent: accent)
            Scoreboard()
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
                .background(Palette.background.opacity(0.85))

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 14) {
                        if let motion = model.currentMotion {
                            MotionCardView(motion: motion)
                                .id(motion.id)
                            if model.phase != .answering, let result = model.state.result {
                                ResultPanel(motion: motion, result: result)
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: model.phase) {
                    // The decided card collapses to its title, so its top keeps the result in view.
                    withAnimation {
                        proxy.scrollTo(model.currentMotion?.id, anchor: .top)
                    }
                }
            }

            if model.phase == .answering {
                RulingControls()
            } else if model.phase == .result {
                NextMotionBar()
            }
        }
        .overlay {
            if model.showingResults {
                ResultsOverlay()
            }
        }
        .sensoryFeedback(trigger: model.history.count) { _, _ in
            switch model.history.last?.result.outcome {
            case .correct: .success
            case .wrong: .error
            case .split: .warning
            case nil: nil
            }
        }
    }
}

private struct GameHeader: View {
    @Environment(GameModel.self) private var model
    let accent: Color
    @State private var confirmingExit = false

    /// Leaving a Challenge docket midway forfeits it, so ask first.
    private var docketInProgress: Bool {
        model.mode == .challenge && model.phase != .complete && !model.history.isEmpty
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Button("← MENU") {
                if docketInProgress { confirmingExit = true } else { model.goToMenu() }
            }
                .buttonStyle(OutlineButtonStyle(color: accent))
                .confirmationDialog("Leave this docket?", isPresented: $confirmingExit, titleVisibility: .visible) {
                    Button("Leave Docket", role: .destructive) { model.goToMenu() }
                } message: {
                    Text("Your rulings so far stay in Review Last Docket.")
                }
            Text("// \(model.sessionLabel) //")
                .juristFont(.heading)
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .trailing, spacing: 2) {
                Text(model.mode == .study ? "STUDY · UNTIMED" : "CHALLENGE")
                    .juristFont(.caption)
                    .foregroundStyle(Palette.secondaryText)
                Text("CASE \(min(model.currentIndex + 1, model.deck.count)) OF \(model.deck.count)")
                    .juristFont(.label)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Palette.background.opacity(0.92))
        .overlay(alignment: .bottom) { accent.frame(height: 2) }
    }
}

/// Reputation, tallies, streak, and the Challenge clock.
private struct Scoreboard: View {
    @Environment(GameModel.self) private var model

    var body: some View {
        let state = model.state

        VStack(spacing: 10) {
            if model.mode == .challenge {
                VStack(spacing: 4) {
                    HStack {
                        Text("JUDICIAL REPUTATION")
                        Spacer()
                        Text("\(state.rep)")
                    }
                    .juristFont(.label)
                    ProgressView(value: Double(state.rep), total: 100)
                        .tint(state.rep <= 25 ? Palette.red : state.rep <= 50 ? Palette.yellow : Palette.green)
                        .animation(.easeOut, value: state.rep)
                }
                .accessibilityElement(children: .combine)
            }

            HStack(spacing: 16) {
                Label("\(state.correct)", systemImage: "checkmark")
                    .foregroundStyle(Palette.green)
                    .accessibilityLabel("\(state.correct) correct")
                Label("\(state.wrong)", systemImage: "xmark")
                    .foregroundStyle(Palette.red)
                    .accessibilityLabel("\(state.wrong) missed")
                Label("\(state.splits)", systemImage: "equal")
                    .foregroundStyle(Palette.yellow)
                    .accessibilityLabel("\(state.splits) split")
                Spacer()
                Text("STREAK").foregroundStyle(Palette.secondaryText)
                Text(state.streak > 0 ? "▲ \(state.streak) CORRECT" : state.streak < 0 ? "▼ \(-state.streak) WRONG" : "—")
                    .foregroundStyle(state.streak > 0 ? Palette.green : state.streak < 0 ? Palette.red : Palette.secondaryText)
            }
            .juristFont(.label)

            if model.mode == .challenge {
                if state.authority || state.warning {
                    Text(state.authority ? "JUDICIAL AUTHORITY · BASE REP LOSS HALVED" : "WARNING · NEXT WRONG = REMOVED")
                        .juristFont(.caption)
                        .foregroundStyle(state.authority ? Palette.green : Palette.red)
                }
                if model.phase == .answering {
                    ChallengeClock()
                }
            }
        }
    }
}

private struct ChallengeClock: View {
    @Environment(GameModel.self) private var model

    var body: some View {
        let limit = Double(model.currentMotion?.difficulty.timeLimit ?? 55)
        let remaining = model.remaining
        let color = remaining > limit * 0.6 ? Palette.green : remaining > limit * 0.3 ? Palette.yellow : Palette.red

        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(remaining > 0 ? "\(Int(remaining.rounded(.up)))" : "OT")
                .juristFont(.display)
                .monospacedDigit()
                .foregroundStyle(color)
                .contentTransition(.numericText(countsDown: true))
            Text(model.isPaused ? "PAUSED" : remaining > 0 ? "SEC" : "−\(Int((-remaining / 2).rounded(.down))) FROM AWARD / EXTRA LOSS")
                .juristFont(.caption)
                .foregroundStyle(Palette.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A motion before the court. Swipe left to deny or right to grant while answering.
struct MotionCardView: View {
    @Environment(GameModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let motion: Motion
    @State private var offset: CGFloat = 0
    @State private var isHorizontal = false

    var body: some View {
        let accent = Palette.accent(for: motion.trackKey)
        let answering = model.phase == .answering
        // An undecided Challenge card stays hidden while the clock is paused.
        let concealed = answering && model.isPaused && model.mode == .challenge

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("MOTION BEFORE THE COURT")
                    .juristFont(.caption)
                    .foregroundStyle(Palette.secondaryText)
                Spacer()
                Text(motion.difficulty.rawValue.uppercased())
                    .juristFont(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .foregroundStyle(Palette.color(for: motion.difficulty))
                    .overlay(Capsule().strokeBorder(Palette.color(for: motion.difficulty)))
            }
            Text("\(motion.party.uppercased())'S COUNSEL")
                .juristFont(.label)
                .foregroundStyle(accent)
            Text(motion.title)
                .juristFont(.heading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if answering {
                VStack(alignment: .leading, spacing: 4) {
                    Text("RECORD")
                        .juristFont(.caption)
                        .foregroundStyle(Palette.secondaryText)
                    Text(motion.flavor)
                        .juristFont(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 10) { options }
                    VStack(spacing: 10) { options }
                }

                Text("Tap a ruling, or swipe left to deny and right to grant")
                    .juristFont(.caption)
                    .foregroundStyle(Palette.secondaryText)
                    .frame(maxWidth: .infinity)
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(swipeColor ?? accent, lineWidth: 3)
        .overlay(alignment: offset < 0 ? .topTrailing : .topLeading) {
            if let swipeColor {
                Text(offset < 0 ? "DENY" : "GRANT")
                    .juristFont(.display)
                    .foregroundStyle(swipeColor)
                    .padding(12)
                    .accessibilityHidden(true)
            }
        }
        .blur(radius: concealed ? 14 : 0)
        .offset(x: offset)
        .rotationEffect(.degrees(reduceMotion ? 0 : offset * 0.025))
        .simultaneousGesture(swipe, including: answering ? .all : .subviews)
    }

    @ViewBuilder
    private var options: some View {
        RulingOption(ruling: .deny, action: motion.ruling.deny) { model.rule(.deny) }
        RulingOption(ruling: .grant, action: motion.ruling.grant) { model.rule(.grant) }
    }

    private var swipeColor: Color? {
        offset < -40 ? Palette.red : offset > 40 ? Palette.green : nil
    }

    /// Horizontal drags move the card; vertical drags are left to the scroll view.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 16)
            .onChanged { value in
                let dx = value.translation.width, dy = value.translation.height
                if !isHorizontal {
                    guard abs(dx) > 1.5 * abs(dy) else { return }
                    isHorizontal = true
                }
                offset = max(-110, min(110, dx))
            }
            .onEnded { value in
                let dx = value.translation.width, dy = value.translation.height
                let commit = isHorizontal && abs(dx) > 80 && abs(dx) > 1.5 * abs(dy)
                withAnimation(.snappy) { offset = 0 }
                isHorizontal = false
                if commit { model.rule(dx < 0 ? .deny : .grant) }
            }
    }
}

private struct RulingOption: View {
    let ruling: Ruling
    let action: String
    let perform: () -> Void

    var body: some View {
        let color = ruling == .grant ? Palette.green : Palette.red

        Button(action: perform) {
            VStack(spacing: 4) {
                Text(ruling == .grant ? "GRANT →" : "← DENY")
                    .juristFont(.label)
                Text(action)
                    .juristFont(.caption)
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(10)
            .foregroundStyle(color)
            .overlay(Rectangle().strokeBorder(color.opacity(0.7), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(ruling.rawValue.capitalized): \(action)")
    }
}

/// Pinned below the result so the next step is always on screen, however long the explanation.
private struct NextMotionBar: View {
    @Environment(GameModel.self) private var model

    var body: some View {
        let color = model.state.result.map { Palette.color(for: $0.outcome) } ?? Palette.green

        Button(model.isLastMotion ? "VIEW RESULTS ▶" : "NEXT MOTION ▶") { model.advance() }
            .buttonStyle(OutlineButtonStyle(color: color, filled: true, expands: true))
            .keyboardShortcut(.defaultAction)
            .frame(maxWidth: 640)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Palette.background.opacity(0.92))
    }
}

/// Large DENY / GRANT buttons, also bound to the arrow keys on iPad and Mac keyboards.
private struct RulingControls: View {
    @Environment(GameModel.self) private var model

    var body: some View {
        HStack(spacing: 16) {
            Button("← DENY") { model.rule(.deny) }
                .buttonStyle(OutlineButtonStyle(color: Palette.red, expands: true))
                .keyboardShortcut(.leftArrow, modifiers: [])
            Button("⚑") { model.feedbackMotion = model.currentMotion }
                .buttonStyle(OutlineButtonStyle(color: Palette.secondaryText))
                .accessibilityLabel("Flag this motion")
                .help("Flag this motion")
            Button("GRANT →") { model.rule(.grant) }
                .buttonStyle(OutlineButtonStyle(color: Palette.green, expands: true))
                .keyboardShortcut(.rightArrow, modifiers: [])
        }
        .frame(maxWidth: 640)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Palette.background.opacity(0.92))
        .disabled(model.isPaused)
    }
}
