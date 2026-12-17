import Foundation
import SceneKit
import UIKit
import Combine

final class GameViewModel: ObservableObject {
    @Published var selectedBlockType: BlockType = .grass
    @Published var blockCount: Int = 0
    @Published var statusMessage: String = "Сканируйте поверхность (стол, стул)"
    @Published var isPlaneDetected: Bool = false

    let scene = SCNScene()
    let rootNode = SCNNode()
    let characterNode = SCNNode()

    private(set) var blocks: [PlacedBlock] = []

    private var characterX: Float = 0
    private var characterZ: Float = 0
    private var characterY: Float = 0
    private var velocityY: Float = 0
    private var isJumping = false
    private var runDirection: Float = 1
    private var runSpeed: Float = 0.45
    private var bobPhase: Float = 0

    private(set) var planeAnchorPosition: SCNVector3 = SCNVector3(0, 0, 0)
    private(set) var planeAnchorQuaternion: SCNQuaternion = SCNQuaternion(x: 0, y: 0, z: 0, w: 1)

    private let blockSize: Float = 0.12
    private let bounds: Float = 1.2

    init() {
        scene.rootNode.addChildNode(rootNode)
        rootNode.addChildNode(characterNode)
        buildCharacter()
        scene.rootNode.addChildNode(sceneLights())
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
        let bodyGeo = SCNCapsule(capRadius: 0.045, height: 0.12)
        bodyGeo.firstMaterial = SCNMaterial()
        bodyGeo.firstMaterial?.diffuse.contents = UIColor(red: 0.2, green: 0.35, blue: 0.85, alpha: 1)
        bodyGeo.firstMaterial?.lightingModel = .lambert
        let body = SCNNode(geometry: bodyGeo)
        body.position = SCNVector3(0, 0.10, 0)

        let headGeo = SCNSphere(radius: 0.045)
        headGeo.firstMaterial = SCNMaterial()
        headGeo.firstMaterial?.diffuse.contents = UIColor(red: 0.95, green: 0.78, blue: 0.60, alpha: 1)
        headGeo.firstMaterial?.lightingModel = .lambert
        let head = SCNNode(geometry: headGeo)
        head.position = SCNVector3(0, 0.22, 0)

        let armGeo = SCNCapsule(capRadius: 0.015, height: 0.08)
        armGeo.firstMaterial = SCNMaterial()
        armGeo.firstMaterial?.diffuse.contents = UIColor(red: 0.2, green: 0.35, blue: 0.85, alpha: 1)
        let leftArm = SCNNode(geometry: armGeo)
        leftArm.position = SCNVector3(-0.065, 0.12, 0)
        let rightArm = SCNNode(geometry: armGeo)
        rightArm.position = SCNVector3(0.065, 0.12, 0)

        let legGeo = SCNCapsule(capRadius: 0.018, height: 0.07)
        legGeo.firstMaterial = SCNMaterial()
        legGeo.firstMaterial?.diffuse.contents = UIColor(red: 0.15, green: 0.15, blue: 0.25, alpha: 1)
        let leftLeg = SCNNode(geometry: legGeo)
        leftLeg.position = SCNVector3(-0.025, 0.03, 0)
        let rightLeg = SCNNode(geometry: legGeo)
        rightLeg.position = SCNVector3(0.025, 0.03, 0)

        characterNode.addChildNode(body)
        characterNode.addChildNode(head)
        characterNode.addChildNode(leftArm)
        characterNode.addChildNode(rightArm)
        characterNode.addChildNode(leftLeg)
        characterNode.addChildNode(rightLeg)
        characterNode.name = "character"
    }

    // MARK: - Обновление

    func update(deltaTime: TimeInterval) {
        let dt = Float(deltaTime)
        guard dt > 0 && dt < 0.1 else { return }

        characterX += runDirection * runSpeed * dt
        if characterX > bounds { characterX = bounds; runDirection = -1 }
        if characterX < -bounds { characterX = -bounds; runDirection = 1 }

        if isJumping {
            velocityY -= 9.8 * dt
            characterY += velocityY * dt
            if characterY <= 0 {
                characterY = 0
                velocityY = 0
                isJumping = false
            }
        }

        bobPhase += dt * 10
        let bob = abs(sin(bobPhase)) * 0.02
        characterNode.position = SCNVector3(characterX, characterY + bob, characterZ)
        let angle: Float = runDirection > 0 ? 0 : .pi
        let q = simd_quatf(angle: angle, axis: simd_float3(0, 1, 0))
        characterNode.rotation = SCNVector4(q.imag.x, q.imag.y, q.imag.z, q.real)

        let swing = sin(bobPhase) * 0.6
        for child in characterNode.childNodes {
            if child.geometry is SCNCapsule {
                let cq = simd_quatf(angle: swing, axis: simd_float3(1, 0, 0))
                child.rotation = SCNVector4(cq.imag.x, cq.imag.y, cq.imag.z, cq.real)
            }
        }
    }

    func jump() {
        guard !isJumping else { return }
        velocityY = 2.2
        isJumping = true
    }

    // MARK: - Блоки

    func placeBlock(at worldPoint: SCNVector3) {
        let size = blockSize
        let local = rootNode.convertPosition(worldPoint, from: nil)`n        let pos = SCNVector3(local.x, local.y + size / 2, local.z)
        placeBlockAtPosition(pos, type: selectedBlockType)
        statusMessage = "Поставлен блок: \(selectedBlockType.displayName)"
    }

    private func placeBlockAtPosition(_ pos: SCNVector3, type: BlockType) {
        let size = blockSize
        let geo = SCNBox(width: CGFloat(size), height: CGFloat(size), length: CGFloat(size), chamferRadius: 0.005)
        let mat = SCNMaterial()
        mat.diffuse.contents = type.color
        mat.lightingModel = .lambert
        if let emissive = type.emissive {
            mat.emission.contents = emissive
            mat.emission.intensity = 0.8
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
        let node = block.node
        let scale = SCNAction.scale(to: 0.01, duration: 0.25)
        let remove = SCNAction.removeFromParentNode()
        node.runAction(.sequence([scale, remove]))
        blocks.removeAll { $0.id == block.id }
        blockCount = blocks.count
        statusMessage = "Разрушен блок: \(block.type.displayName)"
    }

    func clearBlocks() {
        for b in blocks { b.node.removeFromParentNode() }
        blocks.removeAll()
        blockCount = 0
        statusMessage = "Мир очищен"
    }

    // MARK: - Сохранение / загрузка

    func saveWorld() {
        let anchorPos = planeAnchorPosition
        let anchorQuat = planeAnchorQuaternion

        let savedBlocks = blocks.map { b -> SavedBlock in
            let local = b.position
            return SavedBlock(type: b.type, position: [local.x, local.y, local.z])
        }

        let world = SavedWorld(
            anchorPosition: [anchorPos.x, anchorPos.y, anchorPos.z],
            anchorQuaternion: [anchorQuat.x, anchorQuat.y, anchorQuat.z, anchorQuat.w],
            blocks: savedBlocks,
            characterX: characterX,
            characterZ: characterZ
        )

        do {
            try SaveManager.shared.save(world: world)
            statusMessage = "Мир сохранён (прикреплён к поверхности)"
        } catch {
            statusMessage = "Ошибка сохранения: \(error.localizedDescription)"
        }
    }

    func loadWorld() {
        do {
            let world = try SaveManager.shared.load()
            clearBlocks()

            let anchorPos = planeAnchorPosition
            let anchorQuat = planeAnchorQuaternion

            for sb in world.blocks {
                let local = SCNVector3(sb.position[0], sb.position[1], sb.position[2])
                let worldPos = local
                placeBlockAtPosition(worldPos, type: sb.type)
            }

            characterX = world.characterX
            characterZ = world.characterZ
            characterY = 0
            isJumping = false
            velocityY = 0

            statusMessage = "Мир загружен (\(world.blocks.count) блоков)"
        } catch {
            statusMessage = "Нет сохранённого мира"
        }
    }

    // MARK: - Якорь плоскости

    func updatePlaneAnchor(position: SCNVector3, quaternion: SCNQuaternion) {
        planeAnchorPosition = position
        planeAnchorQuaternion = quaternion
        isPlaneDetected = true
        statusMessage = "Поверхность обнаружена — можно ставить блоки"

        // Перемещаем корневой узел на плоскость
        rootNode.position = position
        rootNode.rotation = SCNVector4(quaternion.x, quaternion.y, quaternion.z, quaternion.w)
    }

    private func worldToAnchor(_ world: SCNVector3, anchorPos: SCNVector3, anchorQuat: SCNQuaternion) -> SCNVector3 {
        let delta = simd_float3(world.x - anchorPos.x, world.y - anchorPos.y, world.z - anchorPos.z)
        let q = simd_quatf(ix: anchorQuat.x, iy: anchorQuat.y, iz: anchorQuat.z, r: anchorQuat.w)
        let inv = simd_quatf(ix: -q.imag.x, iy: -q.imag.y, iz: -q.imag.z, r: q.real)
        let m = simd_float3x3(inv)
        let local = m * delta
        return SCNVector3(local.x, local.y, local.z)
    }

    private func anchorToWorld(_ local: SCNVector3, anchorPos: SCNVector3, anchorQuat: SCNQuaternion) -> SCNVector3 {
        let q = simd_quatf(ix: anchorQuat.x, iy: anchorQuat.y, iz: anchorQuat.z, r: anchorQuat.w)
        let m = simd_float3x3(q)
        let world = m * simd_float3(local.x, local.y, local.z)
        return SCNVector3(world.x + anchorPos.x, world.y + anchorPos.y, world.z + anchorPos.z)
    }
}