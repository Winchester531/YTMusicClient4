import Foundation
import UIKit

/// 10 видов блоков
enum BlockType: String, Codable, CaseIterable {
    case grass, dirt, stone, wood, sand, snow, brick, glass, lava, obsidian

    var displayName: String {
        switch self {
        case .grass: return "Трава"
        case .dirt: return "Глина"
        case .stone: return "Камень"
        case .wood: return "Дерево"
        case .sand: return "Песок"
        case .snow: return "Снег"
        case .brick: return "Кирпич"
        case .glass: return "Стекло"
        case .lava: return "Лава"
        case .obsidian: return "Обсидиан"
        }
    }

    var color: UIColor {
        switch self {
        case .grass: return UIColor(red: 0.30, green: 0.72, blue: 0.25, alpha: 1)
        case .dirt: return UIColor(red: 0.55, green: 0.38, blue: 0.22, alpha: 1)
        case .stone: return UIColor(red: 0.45, green: 0.45, blue: 0.48, alpha: 1)
        case .wood: return UIColor(red: 0.62, green: 0.42, blue: 0.22, alpha: 1)
        case .sand: return UIColor(red: 0.90, green: 0.82, blue: 0.55, alpha: 1)
        case .snow: return UIColor(red: 0.95, green: 0.97, blue: 1.00, alpha: 1)
        case .brick: return UIColor(red: 0.72, green: 0.32, blue: 0.25, alpha: 1)
        case .glass: return UIColor(red: 0.75, green: 0.90, blue: 1.00, alpha: 0.35)
        case .lava: return UIColor(red: 1.00, green: 0.35, blue: 0.05, alpha: 1)
        case .obsidian: return UIColor(red: 0.18, green: 0.10, blue: 0.28, alpha: 1)
        }
    }

    var emissive: UIColor? {
        switch self {
        case .lava: return UIColor(red: 1.0, green: 0.45, blue: 0.05, alpha: 1)
        default: return nil
        }
    }

    var isTransparent: Bool { self == .glass }
}
