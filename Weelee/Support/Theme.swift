import SwiftUI

/// Weelee's brand colours, matching the React Native app's theme.
extension Color {
    static let weeleeAccent = Color(hex: 0x6FB203)
    static let weeleeTint = Color(hex: 0xEEF6DF)
    static let weeleeInk = Color(hex: 0x1E1E1E)
    static let weeleeMuted = Color(hex: 0x63686E)
    static let weeleeLine = Color(hex: 0xE2E2E7)
    static let weeleeSurface = Color(hex: 0xF4F4F6)
    static let weeleeSuccess = Color(hex: 0x3F6B00)
    static let weeleeSuccessBg = Color(hex: 0xE7F3D0)
    static let weeleeDanger = Color(hex: 0xC9281C)
    static let weeleeDangerBg = Color(hex: 0xFDECEA)
    static let weeleeInfo = Color(hex: 0x0B5C8A)
    static let weeleeInfoBg = Color(hex: 0xE1F3FD)
    static let weeleeLink = Color(hex: 0x4A7700)

    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
