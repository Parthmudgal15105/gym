import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255, opacity: opacity)
    }
}

/// Design tokens from the web app's stylesheet. Dark is the primary look; light keeps the same structure.
struct Palette {
    let paper, sidebar, panel, line, details: Color
    let day, dayOther, dayLine, dayOtherLine, daySelected: Color
    let statTop, statBottom: Color
    let soft, raised, art: Color
    let text, secondary: Color
    let accent, accentText, onAccent: Color
    let navActive, navActiveText: Color
    let chosen, chosenText, activeBorder, activeFill: Color
    let input, inputLine: Color
    let positive: Color

    static let dark = Palette(
        paper: Color(hex: 0x1c1c1e), sidebar: Color(hex: 0x171719), panel: Color(hex: 0x272729), line: Color(hex: 0x3b3b3e), details: Color(hex: 0x222224),
        day: Color(hex: 0x2c2c2f), dayOther: Color(hex: 0x252527), dayLine: Color(hex: 0x3b3b3e), dayOtherLine: Color(hex: 0x323235), daySelected: Color(hex: 0x3b3522),
        statTop: Color(hex: 0x2b2b2e), statBottom: Color(hex: 0x252527),
        soft: Color(hex: 0x252527), raised: Color(hex: 0x303032), art: Color(hex: 0x232325),
        text: Color(hex: 0xf5f5f7), secondary: Color(hex: 0xaeaeb2),
        accent: Color(hex: 0xffd60a), accentText: Color(hex: 0xffe16a), onAccent: Color(hex: 0x171717),
        navActive: Color(hex: 0x3c3520), navActiveText: Color(hex: 0xffe16a),
        chosen: Color(hex: 0x403a25), chosenText: Color(hex: 0xffe783), activeBorder: Color(hex: 0xa58f3d), activeFill: Color(hex: 0x383426),
        input: Color(hex: 0x353537), inputLine: Color(hex: 0x48484b),
        positive: Color(hex: 0xa7d8b0))

    static let light = Palette(
        paper: Color(hex: 0xf5f5f7), sidebar: Color(hex: 0xececee), panel: .white, line: Color(hex: 0xe1e1e4), details: Color(hex: 0xf8f8f9),
        day: .white, dayOther: Color(hex: 0xf4f4f6), dayLine: Color(hex: 0xe4e4e7), dayOtherLine: Color(hex: 0xececef), daySelected: Color(hex: 0xfff6cc),
        statTop: .white, statBottom: Color(hex: 0xf8f8fa),
        soft: Color(hex: 0xf0f0f2), raised: .white, art: Color(hex: 0x232325),
        text: Color(hex: 0x1c1c1e), secondary: Color(hex: 0x6e6e73),
        accent: Color(hex: 0xffd60a), accentText: Color(hex: 0x8a6d00), onAccent: Color(hex: 0x171717),
        navActive: Color(hex: 0xfff1b0), navActiveText: Color(hex: 0x6b5500),
        chosen: Color(hex: 0xfff4c2), chosenText: Color(hex: 0x6b5500), activeBorder: Color(hex: 0xd0a600), activeFill: Color(hex: 0xfff8db),
        input: .white, inputLine: Color(hex: 0xd8d8dc),
        positive: Color(hex: 0x2f8a46))
}

private struct PaletteKey: EnvironmentKey { static let defaultValue = Palette.dark }
extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

extension BodyPart {
    /// Pill background and foreground, from the web app's `colors` table.
    var colors: (bg: Color, fg: Color) {
        switch self {
        case .chest: (Color(hex: 0x4b402c), Color(hex: 0xf4c96a))
        case .back: (Color(hex: 0x32463b), Color(hex: 0xa7d8b0))
        case .tricep: (Color(hex: 0x3d3d4f), Color(hex: 0xb8b8e8))
        case .bicep: (Color(hex: 0x493a40), Color(hex: 0xe5aebb))
        case .legs: (Color(hex: 0x31444a), Color(hex: 0x9ccbd3))
        case .shoulders: (Color(hex: 0x4c422e), Color(hex: 0xe5cb81))
        case .abs: (Color(hex: 0x344641), Color(hex: 0x9ed2bd))
        }
    }
}

enum Metrics {
    #if os(macOS)
    static let isCompact = false
    #else
    static let isCompact = true
    #endif
}

extension Font {
    static func gym(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }
}
