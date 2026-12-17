import Foundation
import SceneKit

struct PlacedBlock: Identifiable {
    let id = UUID()
    let type: BlockType
    var node: SCNNode
    var position: SCNVector3
}

struct SavedBlock: Codable {
    var type: BlockType
    var position: [Float]
}

struct WorldEntry: Identifiable, Codable {
    var id: UUID
    var name: String
    var blocks: [SavedBlock]
    var characterX: Float
    var characterZ: Float
    var anchorPosition: [Float]
    var anchorQuaternion: [Float]
}

final class SaveManager {
    static let shared = SaveManager()

    private var fileURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("worlds.json")
    }

    func loadWorlds() -> [WorldEntry] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? JSONDecoder().decode([WorldEntry].self, from: data)) ?? []
    }

    func saveWorlds(_ worlds: [WorldEntry]) {
        guard let data = try? JSONEncoder().encode(worlds) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
