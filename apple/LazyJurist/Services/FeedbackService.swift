import Foundation

/// Sends motion feedback to the same Formspree form the website uses.
enum FeedbackService {
    private static let endpoint = URL(string: "https://formspree.io/f/xpqyygpq")!

    struct SendError: Error {}

    static func send(motion: Motion, trackName: String, message: String, email: String) async throws {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        var components = URLComponents()
        components.queryItems = [
            URLQueryItem(name: "source", value: "LazyJurist iOS/macOS app"),
            URLQueryItem(name: "motion_id", value: motion.id),
            URLQueryItem(name: "motion_title", value: motion.title),
            URLQueryItem(name: "track", value: trackName),
            URLQueryItem(name: "correct_ruling", value: motion.correctRuling.rawValue),
            URLQueryItem(name: "citation", value: motion.citation),
            URLQueryItem(name: "email", value: email),
            URLQueryItem(name: "message", value: message),
        ]
        // URLComponents leaves "+" unescaped, which form decoding would read as a space.
        let body = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B") ?? ""
        request.httpBody = Data(body.utf8)

        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw SendError()
        }
    }
}
