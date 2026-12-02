import SwiftUI

enum EQColorScheme: String, CaseIterable, Identifiable {
    case neonCyan   = "Neon Cyan"
    case neonGreen  = "Neon Vert"
    case retroAmber = "Ambre"
    case synthwave  = "Synthwave"
    case fire       = "Feu"

    var id: String { rawValue }

    var primaryColor: Color {
        switch self {
        case .neonCyan:   return Color(red: 0,    green: 1,    blue: 1)
        case .neonGreen:  return Color(red: 0.2,  green: 1,    blue: 0.2)
        case .retroAmber: return Color(red: 1,    green: 0.7,  blue: 0)
        case .synthwave:  return Color(red: 0.85, green: 0.1,  blue: 1)
        case .fire:       return Color(red: 1,    green: 0.35, blue: 0)
        }
    }

    var gradient: [Color] {
        switch self {
        case .neonCyan:
            return [Color(red: 0, green: 0.2, blue: 0.9),
                    Color(red: 0, green: 0.9, blue: 1),
                    Color.white]
        case .neonGreen:
            return [Color(red: 0,   green: 0.5, blue: 0),
                    Color(red: 0.2, green: 1,   blue: 0.2),
                    Color.white]
        case .retroAmber:
            return [Color(red: 0.7, green: 0.1, blue: 0),
                    Color(red: 1,   green: 0.7, blue: 0),
                    Color(red: 1,   green: 1,   blue: 0.6)]
        case .synthwave:
            return [Color(red: 0.3, green: 0,   blue: 0.8),
                    Color(red: 0.8, green: 0.1, blue: 1),
                    Color(red: 1,   green: 0.5, blue: 1)]
        case .fire:
            return [Color(red: 0.5, green: 0,    blue: 0),
                    Color(red: 1,   green: 0.35, blue: 0),
                    Color(red: 1,   green: 1,    blue: 0.2)]
        }
    }

    var glowColor: Color { primaryColor }
}
