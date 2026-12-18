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
    let tableNode = SCNNode()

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

    private let blockSize: Float = 0.06
    private let radius: Float = 0.5
    private let characterSize: Float = 0.08
    private let tableHeight: Float = 0.3
    private let tableSize: Float = 0.3
    private let tableX: Float = 0.4
    private let tableZ: Float = 0.4

    var obstacleCheck: ((SCNVector3, SCNVector3, Float) -> Bool)?

    private static var geometryCache: [BlockType: SCNBox] = [:]
    private static var materialCache: [BlockType: SCNMaterial] = [:]

    init() {
        scene.rootNode.addChildNode(rootNode)
        rootNode.addChildNode(characterNode)
        rootNode.addChildNode(radiusNode)
        buildCharacter()
        buildRadius()
        buildTable()
        scene.rootNode.addChildNode(sceneLights())
        loadWorldsList()
    }

    private func sceneLights() -> SCNNode {
        let container = SCNNode()
        let omni = SCNLight()
        omni.type = .omni
        omni.intensity = 4000
        let omniNode = SCNNode()
        omniNode.light = omni
        omniNode.position = SCNVector3(0, 1.5, 0)
        container.addChildNode(omniNode)
        let dir = SCNLight()
        dir.type = .directional
        dir.intensity = 2000
        dir.castsShadow = false
        let dirNode = SCNNode()
        dirNode.light = dir
        dirNode.rotation = SCNVector4(0, 0, 0.5, 0.866)
        container.addChildNode(dirNode)
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 1500
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        container.addChildNode(ambientNode)
        return container
    }

    private func buildCharacter() {
        let geo = SCNBox(width: CGFloat(characterSize), height: CGFloat(characterSize), length: CGFloat(characterSize), chamferRadius: 0)
        let mat = SCNMaterial()
        mat.diffuse.contents = UIColor(red: 0.3, green: 0.5, blue: 1.0, alpha: 1)
        mat.emission.contents = UIColor(red: 0.3, green: 0.5, blue: 1.0, alpha: 1)
        mat.emission.intensity = 0.5
        mat.lightingModel = .lambert
        geo.firstMaterial = mat
        let node = SCNNode(geometry: geo)
        node.position = SCNVector3(0, characterSize / 2, 0)
        characterNode.addChildNode(node)
        characterNode.name = "character"
    }

    private func buildRadius() {
        let geo = SCNCylinder(radius: CGFloat(radius), height: 0.003)
        let mat = SCNMaterial()
        mat.diffuse.contents = UIColor(red: 1, green: 1, blue: 1, alpha: 0.25)
        mat.lightingModel = .constant
        mat.transparency = 0.4
        mat.isDoubleSided = true
        geo.firstMaterial = mat
        let node = SCNNode(geometry: geo)
        node.position = SCNVector3(0, 0.002, 0)
        radiusNode.addChildNode(node)
    }

    private func buildTable() {
        let geo = SCNBox(width: CGFloat(tableSize), height: 0.03, length: CGFloat(tableSize), chamferRadius: 0)
        let mat = SCNMaterial()
        mat.diffuse.contents = UIColor(red: 0.55, green: 0.38, blue: 0.22, alpha: 1)
        mat.lightingModel = .lambert
        geo.firstMaterial = mat
        let top = SCNNode(geometry: geo)
        top.position = SCNVector3(tableX, tableHeight, tableZ)
        top.name = "table"
        tableNode.addChildNode(top)

        // Ноги стола
        let legGeo = SCNBox(width: 0.03, height: CGFloat(tableHeight), length: 0.03, chamferRadius: 0)
        let legMat = SCNMaterial()
        legMat.diffuse.contents = UIColor(red: 0.45, green: 0.30, blue: 0.18, alpha: 1)
        legMat.lightingModel = .lambert
        legGeo.firstMaterial = legMat
        let half = tableSize / 2 - 0.02
        let positions: [(Float, Float)] = [(-half, -half), (half, -half), (-half, half), (half, half)]
        for (lx, lz) in positions {
            let leg = SCNNode(geometry: legGeo)
            leg.position = SCNVector3(tableX + lx, tableHeight / 2, tableZ + lz)
            tableNode.addChildNode(leg)
        }

        rootNode.addChildNode(tableNode)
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
                let step = speed * dt
                let nx = characterX + (dx / dist) * step
                let nz = characterZ + (dz / dist) * step

                let blockCollide = wouldCollide(x: nx, z: nz)
                let worldCollide = checkWorldObstacle(nx: nx, nz: nz, dx: dx, dz: dz, dist: dist)

                if !blockCollide && !worldCollide {
                    characterX = nx
                    characterZ = nz
                    let angle = atan2(dx, dz)
                    let q = simd_quatf(angle: angle, axis: simd_float3(0, 1, 0))
                    characterNode.rotation = SCNVector4(q.imag.x, q.imag.y, q.imag.z, q.real)
                } else if !wouldCollide(x: nx, z: characterZ) && !checkWorldObstacle(nx: nx, nz: characterZ, dx: dx, dz: 0, dist: dist) {
                    characterX = nx
                } else if !wouldCollide(x: characterX, z: nz) && !checkWorldObstacle(nx: characterX, nz: nz, dx: 0, dz: dz, dist: dist) {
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
            let landY = findLandingHeight()
            if characterY <= landY {
                characterY = landY
                velocityY = 0
                isJumping = false
            }
        }

        characterNode.position = SCNVector3(characterX, characterY, characterZ)
        radiusNode.position = SCNVector3(characterX, 0, characterZ)
    }

    private func findLandingHeight() -> Float {
        var landY: Float = 0

        // Стол
        let tableHalf = tableSize / 2
        if abs(characterX - tableX) < tableHalf && abs(characterZ - tableZ) < tableHalf {
            landY = max(landY, tableHeight + 0.015)
        }

        // Блоки
        for b in blocks {
            let dx = characterX - b.position.x
            let dz = characterZ - b.position.z
            let half = blockSize / 2
            if abs(dx) < half + characterSize / 2 && abs(dz) < half + characterSize / 2 {
                let blockTop = b.position.y + blockSize / 2
                if blockTop > landY && characterY >= blockTop - 0.02 {
                    landY = blockTop
                }
            }
        }

        return landY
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
        // Стол (коллизия по краям)
        let tableHalf = tableSize / 2
        if abs(x - tableX) < tableHalf + charRadius && abs(z - tableZ) < tableHalf + charRadius {
            // Стол не блокирует, если игрок выше стола
            if characterY < tableHeight {
                return true
            }
        }
        return false
    }

    private func checkWorldObstacle(nx: Float, nz: Float, dx: Float, dz: Float, dist: Float) -> Bool {
        guard let check = obstacleCheck else { return false }
        let local = SCNVector3(nx, 0, nz)
        let world = scene.rootNode.convertPosition(local, from: rootNode)
        let dirLocal = SCNVector3(dx / dist, 0, dz / dist)
        var dirWorld = scene.rootNode.convertVector(dirLocal, from: rootNode)
        let len = sqrt(dirWorld.x * dirWorld.x + dirWorld.y * dirWorld.y + dirWorld.z * dirWorld.z)
        if len > 0 {
            dirWorld = SCNVector3(dirWorld.x / len, dirWorld.y / len, dirWorld.z / len)
        }
        let checkDistance: Float = characterSize / 2 + 0.05
        return check(world, dirWorld, checkDistance)
    }

    func jump() {
        guard !isJumping else { return }
        // Если игрок на лестнице — поднимаемся
        if let ladderBlock = blocks.first(where: { $0.type == .ladder && abs($0.position.x - characterX) < blockSize && abs($0.position.z - characterZ) < blockSize }) {
            let newY = ladderBlock.position.y + blockSize
            if newY > characterY {
                characterY = newY
                velocityY = 0
                isJumping = false
                statusMessage = "Climbed ladder"
                return
            }
        }
        velocityY = 2.5
        isJumping = true
    }

    func setTarget(worldPoint: SCNVector3) {
        guard rootNode.parent === scene.rootNode else { return }
        let local = rootNode.convertPosition(worldPoint, from: scene.rootNode)
        targetX = local.x
        targetZ = local.z
        isRunning = true
        statusMessage = "Running to target"
    }

    func placeBlock(at worldPoint: SCNVector3) {
        guard rootNode.parent === scene.rootNode else { return }
        let local = rootNode.convertPosition(worldPoint, from: scene.rootNode)
        // Снап к сетке
        let snappedX = round(local.x / blockSize) * blockSize
        let snappedZ = round(local.z / blockSize) * blockSize
        let pos = SCNVector3(snappedX, blockSize / 2, snappedZ)
        placeBlockAtPosition(pos, type: selectedBlockType)
    }

    private func placeBlockAtPosition(_ pos: SCNVector3, type: BlockType) {
        // Проверка на пересечение с существующими блоками
        for b in blocks {
            if abs(b.position.x - pos.x) < blockSize && abs(b.position.y - pos.y) < blockSize && abs(b.position.z - pos.z) < blockSize {
                return
            }
        }

        let geo = Self.geometryCache[type] ?? Self.makeGeometry(for: type)
        let mat = Self.materialCache[type] ?? Self.makeMaterial(for: type)
        Self.geometryCache[type] = geo
        Self.materialCache[type] = mat

        let node = SCNNode(geometry: geo)
        node.position = pos
        node.name = "block"
        node.geometry?.firstMaterial = mat

        rootNode.addChildNode(node)
        blocks.append(PlacedBlock(type: type, node: node, position: pos))
        blockCount = blocks.count
        statusMessage = "Placed: \(type.displayName)"
    }

    private static func makeGeometry(for type: BlockType) -> SCNBox {
        return SCNBox(width: 0.06, height: 0.06, length: 0.06, chamferRadius: 0)
    }

    private static func makeMaterial(for type: BlockType) -> SCNMaterial {
        let mat = SCNMaterial()
        let texture = type.pixelTexture()
        mat.diffuse.contents = texture
        mat.emission.contents = type.color
        mat.emission.intensity = 0.2
        mat.lightingModel = .lambert
        if let emissive = type.emissive {
            mat.emission.contents = emissive
            mat.emission.intensity = 0.8
        }
        if type.isTransparent {
            mat.transparency = 0.4
            mat.isDoubleSided = true
        }
        return mat
    }

    func breakBlock(_ block: PlacedBlock) {
        guard block.node.parent === rootNode else { return }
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
        guard rootNode.parent === scene.rootNode else { return }
        planeAnchorPosition = worldPoint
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
            characterY: characterY,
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
        characterY = entry.characterY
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

    func setFallbackPosition() {
        let fallbackPos = SCNVector3(0, -0.5, -1.0)
        planeAnchorPosition = fallbackPos
        planeAnchorQuaternion = SCNQuaternion(x: 0, y: 0, z: 0, w: 1)
        rootNode.position = fallbackPos
        rootNode.rotation = SCNVector4(0, 0, 0, 1)
        statusMessage = "No surface detected - character placed in front of camera"
    }

    private var lastAnchorUpdateTime: TimeInterval = 0
    private var lastAnchorPosition: SCNVector3 = SCNVector3(0, 0, 0)

    func updatePlaneAnchor(position: SCNVector3, quaternion: SCNQuaternion) {
        planeAnchorPosition = position
        planeAnchorQuaternion = quaternion
        isPlaneDetected = true
        statusMessage = "Surface detected - place blocks"

        let now = CACurrentMediaTime()
        let dx = position.x - lastAnchorPosition.x
        let dy = position.y - lastAnchorPosition.y
        let dz = position.z - lastAnchorPosition.z
        let dist = sqrt(dx * dx + dy * dy + dz * dz)

        if dist > 0.005 || (now - lastAnchorUpdateTime) > 0.1 {
            lastAnchorPosition = position
            lastAnchorUpdateTime = now
            rootNode.position = position
            rootNode.rotation = SCNVector4(quaternion.x, quaternion.y, quaternion.z, quaternion.w)
        }
    }

    func clearBlocks() {
        for b in blocks { b.node.removeFromParentNode() }
        blocks.removeAll()
        blockCount = 0
        statusMessage = "World cleared"
    }
}