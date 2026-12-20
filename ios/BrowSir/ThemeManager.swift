import SwiftUI
import Combine

enum Theme: String, CaseIterable, Identifiable {
    case dark = "Dark"
    case light = "Light"
    case midnight = "Midnight"
    case forest = "Forest"
    case sunset = "Sunset"

    var id: String { rawValue }

    var scheme: ColorScheme? {
        switch self {
        case .light: return .light
        default: return .dark
        }
    }

    var accent: Color {
        switch self {
        case .dark: return .blue
        case .light: return .blue
        case .midnight: return .purple
        case .forest: return .green
        case .sunset: return .orange
        }
    }

    var background: Color {
        switch self {
        case .dark: return Color(red: 0.08, green: 0.08, blue: 0.10)
        case .light: return Color(red: 0.96, green: 0.96, blue: 0.97)
        case .midnight: return Color(red: 0.05, green: 0.06, blue: 0.14)
        case .forest: return Color(red: 0.06, green: 0.12, blue: 0.08)
        case .sunset: return Color(red: 0.14, green: 0.08, blue: 0.10)
        }
    }

    var surface: Color {
        switch self {
        case .dark: return Color(red: 0.13, green: 0.13, blue: 0.16)
        case .light: return Color(red: 1.0, green: 1.0, blue: 1.0)
        case .midnight: return Color(red: 0.10, green: 0.11, blue: 0.20)
        case .forest: return Color(red: 0.10, green: 0.18, blue: 0.12)
        case .sunset: return Color(red: 0.20, green: 0.12, blue: 0.13)
        }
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

    var scheme: ColorScheme? { current.scheme }
    var accent: Color { current.accent }
    var background: Color { current.background }
    var surface: Color { current.surface }
}
