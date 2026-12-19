import Foundation
import SceneKit
import UIKit
import Combine

final class GameViewModel: ObservableObject {
    @Published var selectedBlockType: BlockType = .grass
    @Published var blockCount: Int = 0
    @Published var statusMessage: String = "Scan a surface"
    @Published var isPlaneDetected: Bool = false
    @Published var worlds: [WorldEntry] = []
    @Published var anchorSelectionMode: Bool = false
    @Published var currentWorldName: String = "No name"
    @Published var showWorldsList: Bool = false
    @Published var isPaused: Bool = false
    @Published var anchorSelected: Bool = false
    let scene = SCNScene()
    let rootNode = SCNNode()
    let characterNode = SCNNode()
    let radiusNode = SCNNode()
    let anchorNode = SCNNode()

    private(set) var blocks: [PlacedBlock] = []

    private var characterX: Float = 0
    private var characterZ: Float = 0
    private var characterY: Float = 0
    private var velocityY: Float = 0
    private var isJumping = false
    private var targetX: Float = 0
    private var targetZ: Float = 0
    private var isRunning = false

    /// Направление джойстика (локальные координаты, x = вправо, z = вперёд)
    var joystickDirection: (x: Float, z: Float) = (0, 0)

    private(set) var planeAnchorPosition: SCNVector3 = SCNVector3(0, 0, 0)
    private(set) var planeAnchorQuaternion: SCNQuaternion = SCNQuaternion(x: 0, y: 0, z: 0, w: 1)

    private let blockSize: Float = 0.06
    private let radius: Float = 0.5
    private let characterSize: Float = 0.08

    var obstacleCheck: ((SCNVector3, SCNVector3, Float) -> Bool)?

    private static var geometryCache: [BlockType: SCNBox] = [:]
    private static var materialCache: [BlockType: SCNMaterial] = [:]

    init() {
        scene.rootNode.addChildNode(rootNode)
        rootNode.addChildNode(characterNode)
        rootNode.addChildNode(radiusNode)
        rootNode.addChildNode(anchorNode)
        buildCharacter()
        buildRadius()
        buildAnchor()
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

    /// Якорь: бумажка с чёрным кружком диаметром 2 см (в реальности)
    private func buildAnchor() {
        // Бумажка 15x15 см
        let paperGeo = SCNBox(width: 0.15, height: 0.003, length: 0.15, chamferRadius: 0)
        let paperMat = SCNMaterial()
        paperMat.diffuse.contents = UIColor(red: 0.98, green: 0.96, blue: 0.90, alpha: 1)
        paperMat.lightingModel = .lambert
        paperGeo.firstMaterial = paperMat
        let paper = SCNNode(geometry: paperGeo)
        paper.position = SCNVector3(0, 0.002, 0)

        // Чёрный кружок 2 см
        let circleGeo = SCNCylinder(radius: 0.01, height: 0.006)
        let circleMat = SCNMaterial()
        circleMat.diffuse.contents = UIColor.black
        circleMat.lightingModel = .constant
        circleGeo.firstMaterial = circleMat
        let circle = SCNNode(geometry: circleGeo)
        circle.position = SCNVector3(0, 0.005, 0)

        // Рамка бумажки
        let borderGeo = SCNBox(width: 0.16, height: 0.001, length: 0.16, chamferRadius: 0)
        let borderMat = SCNMaterial()
        borderMat.diffuse.contents = UIColor(red: 0.6, green: 0.5, blue: 0.4, alpha: 1)
        borderMat.lightingModel = .lambert
        borderGeo.firstMaterial = borderMat
        let border = SCNNode(geometry: borderGeo)
        border.position = SCNVector3(0, 0.001, 0)

        anchorNode.addChildNode(border)
        anchorNode.addChildNode(paper)
        anchorNode.addChildNode(circle)
        anchorNode.position = SCNVector3(0, 0, 0)
    }

    // MARK: - Update

    func update(deltaTime: TimeInterval) {
        let dt = Float(deltaTime)
        guard dt > 0 && dt < 0.1 else { return }
        guard !isPaused else { return }

        // Джойстик
        let jx = joystickDirection.x
        let jz = joystickDirection.z
        let jLen = sqrt(jx * jx + jz * jz)
        if jLen > 0.1 {
            let nx = characterX + jx * 0.35 * dt
            let nz = characterZ + jz * 0.35 * dt
            if !wouldCollide(x: nx, z: nz) && !checkWorldObstacle(nx: nx, nz: nz, dx: jx, dz: jz, dist: max(jLen, 0.001)) {
                characterX = nx
                characterZ = nz
                let angle = atan2(jx, jz)
                let q = simd_quatf(angle: angle, axis: simd_float3(0, 1, 0))
                characterNode.rotation = SCNVector4(q.imag.x, q.imag.y, q.imag.z, q.real)
            }
        }

        // Целевое движение (тап)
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
                // Коллизия только если блок выше уровня игрока
                let blockTop = b.position.y + blockSize / 2
                let blockBottom = b.position.y - blockSize / 2
                if characterY < blockTop - 0.01 && characterY + characterSize > blockBottom {
                    return true
                }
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
        // Высота: на верхнем блоке в этой ячейке
        var y = blockSize / 2
        for b in blocks {
            if abs(b.position.x - snappedX) < blockSize && abs(b.position.z - snappedZ) < blockSize {
                let top = b.position.y + blockSize
                if top > y { y = top }
            }
        }
        let pos = SCNVector3(snappedX, y, snappedZ)
        // Не ставить блок в персонажа
        let dx = pos.x - characterX
        let dz = pos.z - characterZ
        let dist = sqrt(dx * dx + dz * dz)
        if dist < characterSize {
            statusMessage = "Block would be inside character"
            return
        }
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

    /// Ломать блок по мировой точке (через raycast)
    func breakBlockAt(worldPoint: SCNVector3) {
        guard rootNode.parent === scene.rootNode else { return }
        let local = rootNode.convertPosition(worldPoint, from: scene.rootNode)
        // Найти ближайший блок к точке (радиус 3x блока)
        var best: PlacedBlock?
        var bestDist: Float = blockSize * 3
        for b in blocks {
            let dx = b.position.x - local.x
            let dy = b.position.y - local.y
            let dz = b.position.z - local.z
            let dist = sqrt(dx * dx + dy * dy + dz * dz)
            if dist < bestDist {
                bestDist = dist
                best = b
            }
        }
        if let b = best {
            breakBlock(b)
        } else {
            statusMessage = "No block there"
        }
    }

    // MARK: - Anchor selection

    func toggleAnchorSelection() {
        anchorSelectionMode = !anchorSelectionMode
        statusMessage = anchorSelectionMode ? "Tap a surface to set anchor" : "Anchor selection off"
    }

    func selectAnchor(worldPoint: SCNVector3) {
        guard rootNode.parent === scene.rootNode else { return }
        planeAnchorPosition = worldPoint
        planeAnchorQuaternion = SCNQuaternion(x: 0, y: 0, z: 0, w: 1)
        rootNode.position = worldPoint
        rootNode.rotation = SCNVector4(0, 0, 0, 1)
        anchorSelected = true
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

    func refreshWorldsList() {
        loadWorldsList()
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
        anchorSelected = true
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

        // Якорь фиксирован — не двигаем мир при обновлении плоскости
        guard !anchorSelected else { return }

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







