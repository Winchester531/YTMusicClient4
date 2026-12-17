import Foundation
import SceneKit
import UIKit
import Combine

final class GameViewModel: ObservableObject {
    @Published var selectedBlockType: BlockType = .grass
    @Published var blockCount: Int = 0
    @Published var statusMessage: String = "Scan a surface (table, chair)"
    @Published var isPlaneDetected: Bool = false
    @Published var worlds: [WorldEntry] = []
    @Published var anchorSelectionMode: Bool = false
    @Published var currentWorldName: String = "No name"
    @Published var showWorldsList: Bool = false

    let scene = SCNScene()
    let rootNode = SCNNode()
    let characterNode = SCNNode()
    let radiusNode = SCNNode()

    private(set) var blocks: [PlacedBlock] = []

    private var characterX: Float = 0
    private var characterZ: Float = 0
    private var characterY: Float = 0
    private var velocityY: Float = 0
    private var isJumping = false
    private var targetX: Float = 0
    private var targetZ: Float = 0
    private var isRunning = false

    private(set) var planeAnchorPosition: SCNVector3 = SCNVector3(0, 0, 0)
    private(set) var planeAnchorQuaternion: SCNQuaternion = SCNQuaternion(x: 0, y: 0, z: 0, w: 1)

    private let blockSize: Float = 0.12
    private let radius: Float = 0.4
    private let characterSize: Float = 0.06

    init() {
        scene.rootNode.addChildNode(rootNode)
        rootNode.addChildNode(characterNode)
        rootNode.addChildNode(radiusNode)
        buildCharacter()
        buildRadius()
        scene.rootNode.addChildNode(sceneLights())
        loadWorldsList()
    }

    private func sceneLights() -> SCNNode {
        let light = SCNLight()
        light.type = .omni
        light.intensity = 1200
        let node = SCNNode()
        node.light = light
        node.position = SCNVector3(0, 2, 0)
        return node
    }

    private func buildCharacter() {
        let geo = SCNBox(width: CGFloat(characterSize), height: CGFloat(characterSize), length: CGFloat(characterSize), chamferRadius: 0.01)
        let mat = SCNMaterial()
        mat.diffuse.contents = UIColor(red: 0.2, green: 0.35, blue: 0.85, alpha: 1)
        mat.lightingModel = .lambert
        geo.firstMaterial = mat
        let node = SCNNode(geometry: geo)
        node.position = SCNVector3(0, characterSize / 2, 0)
        characterNode.addChildNode(node)
        characterNode.name = "character"
    }

    private func buildRadius() {
        let geo = SCNCylinder(radius: CGFloat(radius), height: 0.002)
        let mat = SCNMaterial()
        mat.diffuse.contents = UIColor(red: 1, green: 1, blue: 1, alpha: 0.12)
        mat.lightingModel = .constant
        mat.transparency = 0.6
        mat.isDoubleSided = true
        geo.firstMaterial = mat
        let node = SCNNode(geometry: geo)
        node.position = SCNVector3(0, 0.001, 0)
        radiusNode.addChildNode(node)
    }

    // MARK: - Update

    func update(deltaTime: TimeInterval) {
        let dt = Float(deltaTime)
        guard dt > 0 && dt < 0.1 else { return }

        if isRunning {
            let dx = targetX - characterX
            let dz = targetZ - characterZ
            let dist = sqrt(dx * dx + dz * dz)
            if dist < 0.02 {
                isRunning = false
            } else {
                let speed: Float = 0.5
                characterX += (dx / dist) * speed * dt
                characterZ += (dz / dist) * speed * dt
                let angle = atan2(dx, dz)
                let q = simd_quatf(angle: angle, axis: simd_float3(0, 1, 0))
                characterNode.rotation = SCNVector4(q.imag.x, q.imag.y, q.imag.z, q.real)
            }
        }

        if isJumping {
            velocityY -= 9.8 * dt
            characterY += velocityY * dt
            if characterY <= 0 {
                characterY = 0
                velocityY = 0
                isJumping = false
            }
        }

        characterNode.position = SCNVector3(characterX, characterY, characterZ)
        radiusNode.position = SCNVector3(characterX, 0, characterZ)
    }

    func jump() {
    private func placeBlockAtPosition(_ pos: SCNVector3, type: BlockType) {
        let geo = SCNBox(width: CGFloat(blockSize), height: CGFloat(blockSize), length: CGFloat(blockSize), chamferRadius: 0.01)
        let mat = SCNMaterial()
        mat.diffuse.contents = type.color
        mat.lightingModel = .lambert
        if let emissive = type.emissive {
            mat.emission.contents = emissive
            mat.emission.intensity = 0.6
        }
        if type.isTransparent {
            mat.transparency = 0.4
            mat.isDoubleSided = true
        }
        geo.firstMaterial = mat

        let node = SCNNode(geometry: geo)
        node.position = pos
        node.name = "block"

        rootNode.addChildNode(node)
        blocks.append(PlacedBlock(type: type, node: node, position: pos))
        blockCount = blocks.count
    }

    func breakBlock(_ block: PlacedBlock) {
        let dx = block.position.x - characterX
        let dz = block.position.z - characterZ
        let dist = sqrt(dx * dx + dz * dz)
        if dist > radius {
            statusMessage = "Too far from character"
            return
        }
        let node = block.node
        let scale = SCNAction.scale(to: 0.01, duration: 0.25)
        let remove = SCNAction.removeFromParentNode()
        node.runAction(.sequence([scale, remove]))
        blocks.removeAll { $0.id == block.id }
        blockCount = blocks.count
        statusMessage = "Broken block: \(block.type.displayName)"
    }

    func clearBlocks() {
        for b in blocks { b.node.removeFromParentNode() }
        blocks.removeAll()
        blockCount = 0
        statusMessage = "World cleared"
    }

    // MARK: - Anchor selection

    func toggleAnchorSelection() {
        anchorSelectionMode = !anchorSelectionMode
        statusMessage = anchorSelectionMode ? "Tap a surface to set anchor" : "Anchor selection off"
    }

    func selectAnchor(worldPoint: SCNVector3) {
        planeAnchorPosition = worldPoint
        planeAnchorQuaternion = SCNQuaternion(x: 0, y: 0, z: 0, w: 1)
        rootNode.position = worldPoint
        rootNode.rotation = SCNVector4(0, 0, 0, 1)
        anchorSelectionMode = false
        statusMessage = "Anchor selected"
    }

    // MARK: - Worlds list

    private func loadWorldsList() {
        worlds = SaveManager.shared.loadWorlds()
    }

    private func saveWorldsList() {
        SaveManager.shared.saveWorlds(worlds)
    }

    func saveCurrentWorld(name: String) {
        let savedBlocks = blocks.map { b -> SavedBlock in
            SavedBlock(type: b.type, position: [b.position.x, b.position.y, b.position.z])
        }
        let entry = WorldEntry(
            id: UUID(),
            name: name,
            blocks: savedBlocks,
            characterX: characterX,
            characterZ: characterZ,
            anchorPosition: [planeAnchorPosition.x, planeAnchorPosition.y, planeAnchorPosition.z],
            anchorQuaternion: [planeAnchorQuaternion.x, planeAnchorQuaternion.y, planeAnchorQuaternion.z, planeAnchorQuaternion.w]
        )
        worlds.append(entry)
        currentWorldName = name
        saveWorldsList()
        statusMessage = "World \"\(name)\" saved"
    }

    func loadWorld(_ entry: WorldEntry) {
        clearBlocks()
        for sb in entry.blocks {
            let local = SCNVector3(sb.position[0], sb.position[1], sb.position[2])
            placeBlockAtPosition(local, type: sb.type)
        }
        characterX = entry.characterX
        characterZ = entry.characterZ
        characterY = 0
        isJumping = false
        velocityY = 0
        isRunning = false
        currentWorldName = entry.name
        statusMessage = "World \"\(entry.name)\" loaded"
    }

    func deleteWorld(_ entry: WorldEntry) {
        worlds.removeAll { $0.id == entry.id }
        saveWorldsList()
        statusMessage = "World \"\(entry.name)\" deleted"
    }

    // MARK: - Plane anchor

    func updatePlaneAnchor(position: SCNVector3, quaternion: SCNQuaternion) {
        planeAnchorPosition = position
        planeAnchorQuaternion = quaternion
        isPlaneDetected = true
        statusMessage = "Surface detected - place blocks"
        rootNode.position = position
        rootNode.rotation = SCNVector4(quaternion.x, quaternion.y, quaternion.z, quaternion.w)
    }
}

        guard !isJumping else { return }
        velocityY = 2.5
        isJumping = true
    }

    func setTarget(worldPoint: SCNVector3) {
        let local = rootNode.convertPosition(worldPoint, from: nil)
        targetX = local.x
        targetZ = local.z
        isRunning = true
        statusMessage = "Running to target"
    }

    func placeBlock(at worldPoint: SCNVector3) {
        let local = rootNode.convertPosition(worldPoint, from: nil)
        let pos = SCNVector3(local.x, local.y + blockSize / 2, local.z)
        placeBlockAtPosition(pos, type: selectedBlockType)
    }
