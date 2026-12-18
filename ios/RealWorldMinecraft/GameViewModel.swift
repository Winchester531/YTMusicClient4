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
    private let characterSize: Float = 0.05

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
        let container = SCNNode()

        let omni = SCNLight()
        omni.type = .omni
        omni.intensity = 1500
        let omniNode = SCNNode()
        omniNode.light = omni
        omniNode.position = SCNVector3(0, 1.5, 0)
        container.addChildNode(omniNode)

        let dir = SCNLight()
        dir.type = .directional
        dir.intensity = 800
        dir.castsShadow = false
        let dirNode = SCNNode()
        dirNode.light = dir
        dirNode.rotation = SCNVector4(0, 0, 0.5, 0.866)
        container.addChildNode(dirNode)

        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 600
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        container.addChildNode(ambientNode)

        return container
    }

    private func buildCharacter() {
        let geo = SCNBox(width: CGFloat(characterSize), height: CGFloat(characterSize), length: CGFloat(characterSize), chamferRadius: 0.008)
        let mat = SCNMaterial()
        mat.diffuse.contents = UIColor(red: 0.2, green: 0.35, blue: 0.85, alpha: 1)
        mat.lightingModel = .lambert
        geo.firstMaterial = mat
        let node = SCNNode(geometry: geo)
        node.position = SCNVector3(0, characterSize / 2, 0)
        characterNode.addChildNode(node)
        characterNode.name = "character"
    }

    // MARK: - Update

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
                let step = speed * dt
                let nx = characterX + (dx / dist) * step
                let nz = characterZ + (dz / dist) * step

                if !wouldCollide(x: nx, z: nz) {
                    characterX = nx
                    characterZ = nz
                    let angle = atan2(dx, dz)
                    let q = simd_quatf(angle: angle, axis: simd_float3(0, 1, 0))
                    characterNode.rotation = SCNVector4(q.imag.x, q.imag.y, q.imag.z, q.real)
                } else if !wouldCollide(x: nx, z: characterZ) {
                    characterX = nx
                } else if !wouldCollide(x: characterX, z: nz) {
                    characterZ = nz
                } else {
                    isRunning = false
                    statusMessage = "Blocked by wall"
                }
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

    private func wouldCollide(x: Float, z: Float) -> Bool {
        let charRadius = characterSize / 2 + 0.01
        let blockHalf = blockSize / 2
        for b in blocks {
            let dx = x - b.position.x
            let dz = z - b.position.z
            if abs(dx) < blockHalf + charRadius && abs(dz) < blockHalf + charRadius {
                return true
            }
        }
        return false
    }

    func jump() {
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

    // MARK: - Anchor selection

    func toggleAnchorSelection() {
        anchorSelectionMode = !anchorSelectionMode
        statusMessage = anchorSelectionMode ? "Tap a surface to set anchor" : "Anchor selection off"
    }

    func selectAnchor(worldPoint: SCNVector3) {
        planeAnchorPosition = worldPoint
        // Keep the current plane quaternion (don't reset to identity)
        rootNode.position = worldPoint
        rootNode.rotation = SCNVector4(planeAnchorQuaternion.x, planeAnchorQuaternion.y, planeAnchorQuaternion.z, planeAnchorQuaternion.w)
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
        // Restore anchor position/rotation so blocks are placed in the right world space
        let anchorPos = SCNVector3(entry.anchorPosition[0], entry.anchorPosition[1], entry.anchorPosition[2])
        let anchorQuat = SCNQuaternion(x: entry.anchorQuaternion[0], y: entry.anchorQuaternion[1], z: entry.anchorQuaternion[2], w: entry.anchorQuaternion[3])
        planeAnchorPosition = anchorPos
        planeAnchorQuaternion = anchorQuat
        rootNode.position = anchorPos
        rootNode.rotation = SCNVector4(anchorQuat.x, anchorQuat.y, anchorQuat.z, anchorQuat.w)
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

    func clearBlocks() {
        for b in blocks { b.node.removeFromParentNode() }
        blocks.removeAll()
        blockCount = 0
        statusMessage = "World cleared"
    }
}
