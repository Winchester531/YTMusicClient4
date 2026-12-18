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
    var characterY: Float
    var anchorPosition: [Float]
    var anchorQuaternion: [Float]

    init(id: UUID, name: String, blocks: [SavedBlock], characterX: Float, characterZ: Float, characterY: Float, anchorPosition: [Float], anchorQuaternion: [Float]) {
        self.id = id
        self.name = name
        self.blocks = blocks
        self.characterX = characterX
        self.characterZ = characterZ
        self.characterY = characterY
        self.anchorPosition = anchorPosition
        self.anchorQuaternion = anchorQuaternion
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        blocks = try container.decode([SavedBlock].self, forKey: .blocks)
        characterX = try container.decode(Float.self, forKey: .characterX)
        characterZ = try container.decode(Float.self, forKey: .characterZ)
        characterY = try container.decodeIfPresent(Float.self, forKey: .characterY) ?? 0
        anchorPosition = try container.decode([Float].self, forKey: .anchorPosition)
        anchorQuaternion = try container.decode([Float].self, forKey: .anchorQuaternion)
    }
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