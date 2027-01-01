import SwiftUI
import UIKit

/// Weelee's brand colours, matching the React Native app's theme, with a dark version of each.
///
/// Everything here is `nonisolated`: UIKit may resolve a dynamic colour off the main thread while
/// it renders, and with MainActor as the default isolation a main-actor closure there would trap
/// (the same kind of crash Pocket had on iOS 27.2).
nonisolated extension Color {
    /// The brand green. Text on it is always `weeleeInk`.
    static let weeleeAccent = Color(hex: 0x6FB203)
    static let weeleeTint = Color(light: 0xEEF6DF, dark: 0x25321A)
    /// Brand near-black. Stays dark in both modes, for text on green or on the white photo labels.
    static let weeleeInk = Color(hex: 0x1E1E1E)
    /// A dark panel with white text on it (finance summary, sell banner). Lifted a little in dark mode.
    static let weeleePanel = Color(light: 0x1E1E1E, dark: 0x2C2C2E)
    /// The strongest colour for selected chips and dark buttons: near-black, or near-white in dark mode.
    static let weeleeStrong = Color(light: 0x1E1E1E, dark: 0xF2F2F4)
    /// Text and icons on `weeleeStrong`.
    static let weeleeOnStrong = Color(light: 0xFFFFFF, dark: 0x1E1E1E)
    static let weeleeMuted = Color(light: 0x63686E, dark: 0xA1A6AC)
    static let weeleeLine = Color(light: 0xE2E2E7, dark: 0x3A3A3C)
    static let weeleeSurface = Color(light: 0xF4F4F6, dark: 0x1C1C1E)
    static let weeleeSuccess = Color(light: 0x3F6B00, dark: 0xA6DA5B)
    static let weeleeSuccessBg = Color(light: 0xE7F3D0, dark: 0x243313)
    static let weeleeDanger = Color(light: 0xC9281C, dark: 0xFF6B5E)
    static let weeleeDangerBg = Color(light: 0xFDECEA, dark: 0x3A1A17)
    static let weeleeInfo = Color(light: 0x0B5C8A, dark: 0x74C6F2)
    static let weeleeInfoBg = Color(light: 0xE1F3FD, dark: 0x12303F)
    static let weeleeLink = Color(light: 0x4A7700, dark: 0x9ED553)

    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
    }

    /// A colour that follows the phone's light or dark setting.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor(light: light, dark: dark))
    }
}

nonisolated extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    convenience init(light: UInt32, dark: UInt32) {
        let lightColor = UIColor(hex: light), darkColor = UIColor(hex: dark)
        self.init { traits in traits.userInterfaceStyle == .dark ? darkColor : lightColor }
    }
}
