import SwiftUI

/// Every colour, space and radius in the app comes from here.
enum Theme {
    enum Palette {
        static let background = Color(hex: 0x090B10)
        static let surface = Color(hex: 0x11151D)
        static let card = Color(hex: 0x171D27)
        static let hairline = Color(hex: 0xF5F7FA).opacity(0.08)
        static let textPrimary = Color(hex: 0xF5F7FA)
        static let textSecondary = Color(hex: 0x929BAA)
        /// Icons, selection and the day ruler.
        static let accent = Color(hex: 0x3478F6)
        /// Accent used as small text.
        static let accentText = Color(hex: 0x6B8FFF)
        /// Filled buttons: darker than `accent` so the label reaches 4.5:1.
        static let accentFill = Color(hex: 0x2A68DB)
        static let success = Color(hex: 0x30C48D)
        static let warning = Color(hex: 0xF5B84B)
        static let danger = Color(hex: 0xF06A72)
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
        static let control: CGFloat = 10
        static let card: CGFloat = 16
    }

    static let press = Animation.easeOut(duration: 0.12)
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
