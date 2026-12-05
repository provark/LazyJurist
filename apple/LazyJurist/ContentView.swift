import SwiftUI

struct ContentView: View {
    @Environment(GameModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var model = model

        Group {
            switch model.screen {
            case .menu:
                MenuView()
            case .game:
                GameView()
            case .review(let fromMenu):
                ReviewView(fromMenu: fromMenu)
            }
        }
        .frame(minWidth: 320, minHeight: 480)
        .overlay {
            // Solid strip behind the status bar so scrolled text doesn't run under it.
            GeometryReader { geometry in
                Palette.background
                    .frame(height: geometry.safeAreaInsets.top)
                    .offset(y: -geometry.safeAreaInsets.top)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .background { CourtroomBackground() }
        .foregroundStyle(Palette.text)
        .tint(Palette.green)
        .environment(\.readableTheme, model.readableTheme)
        .sheet(isPresented: $model.showingHelp, onDismiss: model.dismissHelp) {
            HelpView()
                .environment(\.readableTheme, model.readableTheme)
        }
        .sheet(item: $model.feedbackMotion) { motion in
            FeedbackView(motion: motion)
                .environment(\.readableTheme, model.readableTheme)
        }
        .onChange(of: scenePhase) { _, phase in
            // Leaving the app pauses the Challenge clock instead of counting overtime.
            model.setPaused(phase != .active, for: .background)
        }
    }
}

#Preview {
    ContentView()
        .environment(GameModel(defaults: UserDefaults(suiteName: "preview") ?? .standard))
}
