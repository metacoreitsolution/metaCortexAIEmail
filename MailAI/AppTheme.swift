import SwiftUI

enum AppTheme {
    static let accent = Color(red: 53 / 255, green: 183 / 255, blue: 186 / 255)

    static let bgPrimary = Color.dynamic(light: UIColor(red: 242 / 255, green: 243 / 255, blue: 247 / 255, alpha: 1),
                                         dark: UIColor(red: 9 / 255, green: 12 / 255, blue: 18 / 255, alpha: 1))
    static let bgSecondary = Color.dynamic(light: UIColor.white,
                                           dark: UIColor(red: 24 / 255, green: 28 / 255, blue: 37 / 255, alpha: 1))
    static let cardFill = Color.dynamic(light: UIColor(red: 248 / 255, green: 248 / 255, blue: 251 / 255, alpha: 1),
                                        dark: UIColor(red: 19 / 255, green: 23 / 255, blue: 31 / 255, alpha: 1))

    static let textPrimary = Color.dynamic(light: UIColor(red: 32 / 255, green: 52 / 255, blue: 88 / 255, alpha: 1),
                                           dark: UIColor(red: 239 / 255, green: 243 / 255, blue: 255 / 255, alpha: 1))
    static let textSecondary = Color.dynamic(light: UIColor(red: 114 / 255, green: 123 / 255, blue: 140 / 255, alpha: 1),
                                             dark: UIColor(red: 162 / 255, green: 172 / 255, blue: 193 / 255, alpha: 1))
    static let divider = Color.dynamic(light: UIColor(red: 230 / 255, green: 233 / 255, blue: 239 / 255, alpha: 1),
                                       dark: UIColor(red: 46 / 255, green: 52 / 255, blue: 64 / 255, alpha: 1))
    static let border = Color.dynamic(light: UIColor(red: 199 / 255, green: 236 / 255, blue: 237 / 255, alpha: 1),
                                      dark: UIColor(red: 33 / 255, green: 102 / 255, blue: 106 / 255, alpha: 1))
}

private extension Color {
    static func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { trait in
            trait.userInterfaceStyle == .dark ? dark : light
        })
    }
}
