import SwiftUI

/// Every colour, space and radius in the app comes from here.
enum Theme {
    enum Palette {
        static let background = Color(hex: 0xF4F7FF)
        static let surface = Color(hex: 0xFFFFFF)
        static let card = Color(hex: 0xFFFFFF)
        static let hairline = Color(hex: 0x17213A).opacity(0.08)
        static let textPrimary = Color(hex: 0x17213A)
        /// Darkened from #77839E so that small text stays readable on white.
        static let textSecondary = Color(hex: 0x66718C)
        static let accent = Color(hex: 0x315CEB)
        static let accentText = Color(hex: 0x315CEB)
        static let accentFill = Color(hex: 0x315CEB)
        static let softBlue = Color(hex: 0xAFC5FF)
        static let lightBlue = Color(hex: 0xDCE6FF)
        static let success = Color(hex: 0x35B987)
        static let warning = Color(hex: 0xF2A64A)
        static let danger = Color(hex: 0xEA626C)
        /// Success, warning and danger as text on white.
        static let successText = Color(hex: 0x1B7F5C)
        static let warningText = Color(hex: 0x9A5B12)
        static let dangerText = Color(hex: 0xC23843)
    }

    enum Space {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    enum Radius {
        static let control: CGFloat = 14
        static let card: CGFloat = 22
    }

    static let press = Animation.easeOut(duration: 0.14)
    /// The light falls from the top: the same wash behind every screen.
    static let wash = LinearGradient(colors: [Color(hex: 0xE6EEFF), Palette.background, Palette.background],
                                     startPoint: .top, endPoint: .bottom)
    static let hero = LinearGradient(colors: [Color(hex: 0x4C7BF5), Color(hex: 0x2C51D6)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
