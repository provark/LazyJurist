import SwiftUI

/// Flags a motion for review. Sends only the motion's details and what the player types.
struct FeedbackView: View {
    @Environment(GameModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let motion: Motion
    @State private var email = ""
    @State private var message = ""
    @State private var sending = false
    @State private var status: (text: String, success: Bool)?

    var body: some View {
        let trackName = Track.named(motion.trackKey)?.name ?? motion.trackKey

        NavigationStack {
            Form {
                Section("We welcome your feedback") {
                    Text("RE: “\(motion.title)” (\(trackName))\(model.phase == .answering && model.screen == .game && model.mode == .challenge ? " · Timer paused" : "")")
                        .juristFont(.caption)
                        .foregroundStyle(Palette.secondaryText)
                }
                Section("Comment") {
                    TextField("What seems wrong? e.g. 'The correct ruling should be deny because...'",
                              text: $message, axis: .vertical)
                        .lineLimit(4...10)
                }
                Section("Your email (optional)") {
                    TextField("you@example.com", text: $email)
                        .textContentType(.emailAddress)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        #endif
                }
                if let status {
                    Text(status.text)
                        .foregroundStyle(status.success ? Palette.green : Palette.red)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Flag This Motion")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(sending ? "Sending…" : "Send") { send(trackName: trackName) }
                        .disabled(sending || message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 380)
        #endif
    }

    private func send(trackName: String) {
        sending = true
        status = nil
        Task {
            do {
                try await FeedbackService.send(motion: motion, trackName: trackName, message: message, email: email)
                status = ("Thanks! Your feedback was sent.", true)
                message = ""
            } catch {
                status = ("Could not send. Your comment is still here; please try again.", false)
            }
            sending = false
        }
    }
}
