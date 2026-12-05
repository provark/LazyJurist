import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// Palette from the website's stylesheet.
enum Palette {
    static let background = Color(hex: 0x080C08)
    static let cardBackground = Color(hex: 0x0A140A)
    static let green = Color(hex: 0x00FF41)
    static let red = Color(hex: 0xFF4141)
    static let yellow = Color(hex: 0xFFCC00)
    static let cyan = Color(hex: 0x00CCFF)
    static let orange = Color(hex: 0xFF7A59)
    static let purple = Color(hex: 0xCC66FF)
    static let dimGreen = Color(hex: 0x5A9A5A)
    static let text = Color(hex: 0xD8ECD8)
    static let secondaryText = Color(hex: 0xA8C8A8)

    static func accent(for trackKey: String) -> Color {
        switch trackKey {
        case "crimPro": red
        case "civPro": yellow
        case "conLaw": cyan
        case "recentScotus": orange
        case Track.mixedKey: purple
        default: green
        }
    }

    static func color(for outcome: Outcome) -> Color {
        switch outcome {
        case .correct: green
        case .wrong: red
        case .split: yellow
        }
    }

    static func color(for difficulty: Difficulty) -> Color {
        switch difficulty {
        case .easy: green
        case .medium: yellow
        case .hard: red
        }
    }
}

extension EnvironmentValues {
    /// True for the Readable theme (system font), false for Classic (pixel fonts).
    @Entry var readableTheme = true
}

/// Text roles in the game. Each maps to a pixel font in Classic and a system style in Readable.
enum JuristTextStyle {
    case display
    case heading
    case body
    case label
    case caption

    func font(readable: Bool) -> Font {
        if readable {
            switch self {
            case .display: .title2.weight(.bold)
            case .heading: .headline
            case .body: .body
            case .label: .subheadline.weight(.semibold)
            case .caption: .caption
            }
        } else {
            // Custom fonts still scale with Dynamic Type through `relativeTo`.
            switch self {
            case .display: .custom("PressStart2P-Regular", size: 14, relativeTo: .title2)
            // Press Start 2P's line metrics are too tight for wrapped text, so
            // multi-line headings use VT323 and Press Start is kept for short titles.
            case .heading: .custom("VT323-Regular", size: 26, relativeTo: .headline)
            case .body: .custom("VT323-Regular", size: 22, relativeTo: .body)
            case .label: .custom("VT323-Regular", size: 19, relativeTo: .subheadline)
            case .caption: .custom("VT323-Regular", size: 17, relativeTo: .caption)
            }
        }
    }
}

private struct JuristFont: ViewModifier {
    @Environment(\.readableTheme) private var readable
    let style: JuristTextStyle

    func body(content: Content) -> some View {
        content
            .font(style.font(readable: readable))
            .lineSpacing(!readable && style == .display ? 8 : 0)
    }
}

extension View {
    func juristFont(_ style: JuristTextStyle) -> some View {
        modifier(JuristFont(style: style))
    }

    /// Bordered panel used for cards, results, and review items.
    func panel(_ color: Color, lineWidth: CGFloat = 2) -> some View {
        padding(16)
            .background(Palette.cardBackground.opacity(0.94))
            .overlay(Rectangle().strokeBorder(color, lineWidth: lineWidth))
            .shadow(color: color.opacity(0.18), radius: 12)
    }
}

/// Square-cornered outline button matching the website's tool buttons.
struct OutlineButtonStyle: ButtonStyle {
    var color: Color = Palette.green
    var filled = false
    /// Stretch to fill the available width, e.g. for paired ruling buttons.
    var expands = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .juristFont(.label)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: expands ? .infinity : nil, minHeight: 44)
            .foregroundStyle(filled ? Palette.background : color)
            .background(filled ? color : color.opacity(configuration.isPressed ? 0.2 : 0.06))
            .overlay(Rectangle().strokeBorder(color, lineWidth: 2))
            .opacity(isEnabled ? 1 : 0.4)
            .contentShape(Rectangle())
    }
}

/// Courtroom image with the Classic theme's CRT scanlines and vignette.
struct CourtroomBackground: View {
    @Environment(\.readableTheme) private var readable

    var body: some View {
        ZStack {
            Palette.background
            // Overlaying a clear view keeps the filled image from growing the layout.
            Color.clear
                .overlay {
                    Image(.courtroom)
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
                .opacity(readable ? 0.25 : 0.5)
            if !readable {
                RadialGradient(colors: [Palette.green.opacity(0.04), .black.opacity(0.6)],
                               center: .center, startRadius: 0, endRadius: 700)
                Canvas { context, size in
                    for y in stride(from: 2.0, to: size.height, by: 4) {
                        context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 2)),
                                     with: .color(.black.opacity(0.08)))
                    }
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
