import SwiftUI

enum TaskPingTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case midnight
    case forest
    case sunset

    struct Palette {
        let accent: Color
        let iconTop: Color
        let iconBottom: Color
        let background: Color
        let surface: Color
    }

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .midnight: "Midnight"
        case .forest: "Forest"
        case .sunset: "Sunset"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .light: .light
        case .midnight: .dark
        case .system, .forest, .sunset: nil
        }
    }

    func palette(for systemColorScheme: ColorScheme) -> Palette {
        let isDark = (preferredColorScheme ?? systemColorScheme) == .dark
        switch self {
        case .system, .light:
            return Palette(
                accent: Color(hex: isDark ? 0x6EA3FF : 0x3657C9),
                iconTop: Color(hex: 0x577AE8),
                iconBottom: Color(hex: 0x334FB9),
                background: Color(nsColor: .windowBackgroundColor),
                surface: Color(nsColor: .controlBackgroundColor)
            )
        case .midnight:
            return Palette(
                accent: Color(hex: 0xA9B3FF),
                iconTop: Color(hex: 0x6155C5),
                iconBottom: Color(hex: 0x343073),
                background: Color(hex: 0x171923),
                surface: Color(hex: 0x232638)
            )
        case .forest:
            return Palette(
                accent: Color(hex: isDark ? 0x83D8AA : 0x216745),
                iconTop: Color(hex: 0x357B56),
                iconBottom: Color(hex: 0x194D35),
                background: Color(hex: isDark ? 0x15221C : 0xEAF3EC),
                surface: Color(hex: isDark ? 0x1E3028 : 0xF7FAF7)
            )
        case .sunset:
            return Palette(
                accent: Color(hex: isDark ? 0xFFBE83 : 0x8C4521),
                iconTop: Color(hex: 0xA84E2A),
                iconBottom: Color(hex: 0x73311B),
                background: Color(hex: isDark ? 0x281E1A : 0xF8EEE4),
                surface: Color(hex: isDark ? 0x382820 : 0xFFFAF4)
            )
        }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
