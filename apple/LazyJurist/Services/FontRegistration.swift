import CoreText
import Foundation

/// Registers the bundled pixel fonts at launch, which works the same on iOS and macOS
/// without per-platform Info.plist font keys.
enum FontRegistration {
    static func registerBundledFonts() {
        for name in ["PressStart2P-Regular", "VT323-Regular"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
