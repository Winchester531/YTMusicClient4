import UIKit
import ARKit
import SceneKit
import SwiftUI

final class ARViewController: NSObject, ARSessionDelegate {
    let gameViewModel: GameViewModel
    let arView: ARSCNView
    private var displayLink: CADisplayLink?
    private var lastUpdate: TimeInterval = 0
    private var fallbackTimer: Timer?

    init(gameViewModel: GameViewModel) {
        self.gameViewModel = gameViewModel
        self.arView = ARSCNView(frame: .zero)
        super.init()
    }

    private var isSetup = false

    func setup() {
        guard !isSetup else { return }
        isSetup = true

        arView.scene = gameViewModel.scene
        arView.delegate = self
        arView.session.delegate = self
        arView.automaticallyUpdatesLighting = true
        arView.rendersContinuously = true
        arView.isUserInteractionEnabled = true

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.isLightEstimationEnabled = true
        arView.session.run(config)

        // Fallback: if no plane is detected within 4 seconds, place the character
        // at a default position in front of the camera so the screen is not black.
        fallbackTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            if !self.gameViewModel.isPlaneDetected {
                self.gameViewModel.setFallbackPosition()
            }
        }

        gameViewModel.obstacleCheck = { [weak self] origin, direction, distance in
            guard let self = self else { return false }
            // Normalize direction (horizontal)
            let len = sqrt(direction.x * direction.x + direction.y * direction.y + direction.z * direction.z)
            guard len > 0 else { return false }
            let dir = simd_float3(direction.x / len, direction.y / len, direction.z / len)

            // Check multiple rays: center + two side rays (character radius)
            // to detect walls (vertical planes) and other obstacles.
            let sideOffset: Float = 0.05
            let sideDir = simd_float3(-dir.z, 0, dir.x) // perpendicular (horizontal)
            let sideLen = sqrt(sideDir.x * sideDir.x + sideDir.z * sideDir.z)
            let side = sideLen > 0 ? simd_float3(sideDir.x / sideLen, 0, sideDir.z / sideLen) : simd_float3(1, 0, 0)

            let rays: [(simd_float3, simd_float3)] = [
                (simd_float3(origin.x, origin.y, origin.z), dir),
                (simd_float3(origin.x + side.x * sideOffset, origin.y, origin.z + side.z * sideOffset), dir),
                (simd_float3(origin.x - side.x * sideOffset, origin.y, origin.z - side.z * sideOffset), dir)
            ]

            for (rayOrigin, rayDir) in rays {
                let query = ARRaycastQuery(
                    origin: rayOrigin,
                    direction: rayDir,
                    allowing: .existingPlaneInfinite,
                    alignment: .any
                )
                let results = self.arView.session.raycast(query)
                for result in results {
                    let hitPos = result.worldTransform.columns.3
                    let dx = hitPos.x - rayOrigin.x
                    let dy = hitPos.y - rayOrigin.y
                    let dz = hitPos.z - rayOrigin.z
                    let dist = sqrt(dx * dx + dy * dy + dz * dz)
                    if dist <= distance {
                        return true
                    }
                }
            }
            return false
        }

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        arView.addGestureRecognizer(tap)

        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.4
        arView.addGestureRecognizer(longPress)

        lastUpdate = CACurrentMediaTime()
        displayLink = CADisplayLink(target: self, selector: #selector(tick(_:)))
        displayLink?.add(to: .main, forMode: .common)
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        let dt = now - lastUpdate
        lastUpdate = now
        gameViewModel.update(deltaTime: dt)
    }
    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        guard arView.scene != nil else { return }
        let location = gesture.location(in: arView)
        guard location.x >= 0, location.y >= 0, location.x <= arView.bounds.width, location.y <= arView.bounds.height else { return }

        if gameViewModel.anchorSelectionMode {
            if let query = arView.raycastQuery(from: location, allowing: .existingPlaneInfinite, alignment: .horizontal) {
                let results = arView.session.raycast(query)
                if let first = results.first {
                    let pos = SCNVector3(first.worldTransform.columns.3.x, first.worldTransform.columns.3.y, first.worldTransform.columns.3.z)
                    gameViewModel.selectAnchor(worldPoint: pos)
                }
            }
            return
        }

        let hits = arView.hitTest(location, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.all])
        for hit in hits {
            var node = hit.node
            while node.name != "block" && node.parent != nil {
                node = node.parent!
            }
            if node.name == "block" {
                if let block = gameViewModel.blocks.first(where: { $0.node === node }) {
                    gameViewModel.breakBlock(block)
                    return
                }
            }
        }

        if let query = arView.raycastQuery(from: location, allowing: .existingPlaneInfinite, alignment: .horizontal) {
            let results = arView.session.raycast(query)
            if let first = results.first {
                let pos = SCNVector3(first.worldTransform.columns.3.x, first.worldTransform.columns.3.y, first.worldTransform.columns.3.z)
                gameViewModel.placeBlock(at: pos)
            }
        }
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        guard arView.scene != nil else { return }
        let location = gesture.location(in: arView)
        guard location.x >= 0, location.y >= 0, location.x <= arView.bounds.width, location.y <= arView.bounds.height else { return }

        let hits = arView.hitTest(location, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.all])
        for hit in hits {
            var current = hit.node
            var isCharacter = false
            while current.parent != nil {
                if current.name == "character" { isCharacter = true; break }
                current = current.parent!
            }
            if current.name == "character" { isCharacter = true }
            if isCharacter { return }
        }

        if let query = arView.raycastQuery(from: location, allowing: .existingPlaneInfinite, alignment: .horizontal) {
            let results = arView.session.raycast(query)
            if let first = results.first {
                let pos = SCNVector3(first.worldTransform.columns.3.x, first.worldTransform.columns.3.y, first.worldTransform.columns.3.z)
                gameViewModel.setTarget(worldPoint: pos)
            }
        }
    }

    deinit {
        displayLink?.invalidate()
        fallbackTimer?.invalidate()
    }

    // MARK: - ARSessionDelegate
    func session(_ session: ARSession, didFailWithError error: Error) {
        gameViewModel.statusMessage = "AR error: \(error.localizedDescription)"
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        // Cancel fallback timer once tracking is active
        if fallbackTimer != nil {
            fallbackTimer?.invalidate()
            fallbackTimer = nil
        }
    }

    private func quaternionFromTransform(_ transform: simd_float4x4) -> SCNQuaternion {
        let rotation = simd_float3x3(
            columns: (
                simd_float3(transform.columns.0.x, transform.columns.0.y, transform.columns.0.z),
                simd_float3(transform.columns.1.x, transform.columns.1.y, transform.columns.1.z),
                simd_float3(transform.columns.2.x, transform.columns.2.y, transform.columns.2.z)
            )
        )
        let q = simd_quatf(rotation)
        return SCNQuaternion(x: q.imag.x, y: q.imag.y, z: q.imag.z, w: q.real)
    }
}

extension ARViewController: ARSCNViewDelegate {
    func renderer(_ renderer: SCNSceneRenderer, didAdd node: SCNNode, for anchor: ARAnchor) {
        if anchor is ARPlaneAnchor {
            let position = SCNVector3(anchor.transform.columns.3.x, anchor.transform.columns.3.y, anchor.transform.columns.3.z)
            let q = quaternionFromTransform(anchor.transform)
            gameViewModel.updatePlaneAnchor(position: position, quaternion: q)
        }
    }

    func renderer(_ renderer: SCNSceneRenderer, didUpdate node: SCNNode, for anchor: ARAnchor) {
        if anchor is ARPlaneAnchor {
            let position = SCNVector3(anchor.transform.columns.3.x, anchor.transform.columns.3.y, anchor.transform.columns.3.z)
            let q = quaternionFromTransform(anchor.transform)
            gameViewModel.updatePlaneAnchor(position: position, quaternion: q)
        }
    }
}

