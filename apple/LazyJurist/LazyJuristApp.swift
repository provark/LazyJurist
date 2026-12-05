import SwiftUI

@main
struct LazyJuristApp: App {
    @State private var model: GameModel

    init() {
        FontRegistration.registerBundledFonts()
        _model = State(initialValue: GameModel())
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
        }
        #if os(macOS)
        .defaultSize(width: 760, height: 900)
        .windowResizability(.contentMinSize)
        #endif
    }
}
