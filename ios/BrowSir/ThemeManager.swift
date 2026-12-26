import SwiftUI
import Foundation

enum Theme: String, CaseIterable, Identifiable {
    case dark = "Dark"
    case light = "Light"
    case midnight = "Midnight"
    case ocean = "Ocean"
    case forest = "Forest"
    case sunset = "Sunset"
    case crimson = "Crimson"
    case violet = "Violet"

    var id: String { rawValue }

    var background: Color {
        switch self {
        case .dark: return Color(red: 0.08, green: 0.08, blue: 0.10)
        case .light: return Color(red: 0.96, green: 0.96, blue: 0.97)
        case .midnight: return Color(red: 0.05, green: 0.07, blue: 0.16)
        case .ocean: return Color(red: 0.04, green: 0.12, blue: 0.20)
        case .forest: return Color(red: 0.05, green: 0.14, blue: 0.09)
        case .sunset: return Color(red: 0.18, green: 0.10, blue: 0.08)
        case .crimson: return Color(red: 0.16, green: 0.06, blue: 0.08)
        case .violet: return Color(red: 0.12, green: 0.07, blue: 0.20)
        }
    }

    var accent: Color {
        switch self {
        case .dark: return Color(red: 0.35, green: 0.65, blue: 1.00)
        case .light: return Color(red: 0.10, green: 0.40, blue: 0.95)
        case .midnight: return Color(red: 0.45, green: 0.55, blue: 1.00)
        case .ocean: return Color(red: 0.20, green: 0.80, blue: 0.95)
        case .forest: return Color(red: 0.30, green: 0.85, blue: 0.45)
        case .sunset: return Color(red: 1.00, green: 0.55, blue: 0.25)
        case .crimson: return Color(red: 1.00, green: 0.35, blue: 0.40)
        case .violet: return Color(red: 0.75, green: 0.45, blue: 1.00)
        }
    }

    var scheme: ColorScheme? {
        switch self {
        case .light: return .light
        default: return .dark
        }
    }

    var isDark: Bool {
        self != .light
    }
}

final class ThemeManager: ObservableObject {
    @Published var current: Theme {
        didSet { UserDefaults.standard.set(current.rawValue, forKey: "theme") }
    }

    init() {
        let raw = UserDefaults.standard.string(forKey: "theme") ?? Theme.dark.rawValue
        self.current = Theme(rawValue: raw) ?? .dark
    }

    var background: Color { current.background }
    var accent: Color { current.accent }
    var scheme: ColorScheme? { current.scheme }
}
