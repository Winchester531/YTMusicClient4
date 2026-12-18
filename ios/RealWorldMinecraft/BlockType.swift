import Foundation
import UIKit

/// 11 видов блоков
enum BlockType: String, Codable, CaseIterable {
    case grass, dirt, stone, wood, sand, snow, brick, glass, lava, obsidian, ladder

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
        case .ladder: return "Лестница"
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
        case .ladder: return UIColor(red: 0.55, green: 0.38, blue: 0.22, alpha: 1)
        }
    }

    var emissive: UIColor? {
        switch self {
        case .lava: return UIColor(red: 1.0, green: 0.45, blue: 0.05, alpha: 1)
        default: return nil
        }
    }

    var isTransparent: Bool { self == .glass }

    /// Генерирует пиксельную текстуру 16x16 с шумом в цвете блока
    func pixelTexture() -> UIImage {
        let size = 16
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { _ in
            let base = color
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            base.getRed(&r, green: &g, blue: &b, alpha: &a)
            for y in 0..<size {
                for x in 0..<size {
                    let noise = CGFloat.random(in: -0.12...0.12)
                    let nr = max(0, min(1, r + noise))
                    let ng = max(0, min(1, g + noise))
                    let nb = max(0, min(1, b + noise))
                    let c = UIColor(red: nr, green: ng, blue: nb, alpha: a)
                    c.setFill()
                    UIRectFill(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
            // Светлая рамка сверху-слева
            let lightColor = UIColor(red: min(1, r + 0.15), green: min(1, g + 0.15), blue: min(1, b + 0.15), alpha: a)
            lightColor.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: size, height: 1))
            UIRectFill(CGRect(x: 0, y: 0, width: 1, height: size))
            // Тёмная рамка снизу-справа
            let darkColor = UIColor(red: max(0, r - 0.15), green: max(0, g - 0.15), blue: max(0, b - 0.15), alpha: a)
            darkColor.setFill()
            UIRectFill(CGRect(x: 0, y: size - 1, width: size, height: 1))
            UIRectFill(CGRect(x: size - 1, y: 0, width: 1, height: size))
        }
    }
}