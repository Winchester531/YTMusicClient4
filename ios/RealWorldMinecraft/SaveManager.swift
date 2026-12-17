import Foundation
import SceneKit
import UIKit

struct PlacedBlock: Identifiable {
    let id = UUID()
    let type: BlockType
    var node: SCNNode
    var position: SCNVector3 // локальные координаты (относительно rootNode)
}

struct SavedWorld: Codable {
    var anchorPosition: [Float]   // 3
    var anchorQuaternion: [Float] // 4
    var blocks: [SavedBlock]
    var characterX: Float
    var characterZ: Float
}

struct SavedBlock: Codable {
    var type: BlockType
    var position: [Float] // 3, относительно якоря
}

/// Сохранение мира в файл, прикреплённого к поверхности реального мира (якорь плоскости)
final class SaveManager {
    static let shared = SaveManager()

    private var fileURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("world.json")
    }

    func save(world: SavedWorld) throws {
        let data = try JSONEncoder().encode(world)
        try data.write(to: fileURL, options: .atomic)
    }

    func load() throws -> SavedWorld {
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode(SavedWorld.self, from: data)
    }

    func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }

    func exists() -> Bool {
        FileManager.default.fileExists(atPath: fileURL.path)
    }
}