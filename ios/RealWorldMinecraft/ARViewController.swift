import UIKit
import ARKit
import SceneKit
import SwiftUI

final class ARViewController: NSObject {
    let gameViewModel: GameViewModel
    let arView: ARSCNView
    private var displayLink: CADisplayLink?
    private var lastUpdate: TimeInterval = 0

    init(gameViewModel: GameViewModel) {
        self.gameViewModel = gameViewModel
        self.arView = ARSCNView(frame: .zero)
        super.init()
    }

    func setup() {
        arView.scene = gameViewModel.scene
        arView.delegate = self
        arView.automaticallyUpdatesLighting = true
        arView.rendersContinuously = true
        arView.isUserInteractionEnabled = true
        arView.backgroundColor = .black

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.isLightEstimationEnabled = true
        arView.session.run(config)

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
        let location = gesture.location(in: arView)
        let hits = arView.hitTest(location, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.all])

        // Anchor selection mode
        if gameViewModel.anchorSelectionMode {
            for hit in hits {
                let node = hit.node
                var current = node
                var isCharacter = false
                var isBlock = false
                while current.parent != nil {
                    if current.name == "character" { isCharacter = true; break }
                    if current.name == "block" { isBlock = true; break }
                    current = current.parent!
                }
                if !isCharacter && !isBlock {
                    gameViewModel.selectAnchor(worldPoint: hit.node.worldPosition)
                    return
                }
            }
            return
        }

        // Check block hit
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

        // Place block (skip character)
        for hit in hits {
            let node = hit.node
            var current = node
            var isCharacter = false
            while current.parent != nil {
                if current.name == "character" { isCharacter = true; break }
                current = current.parent!
            }
            if current.name == "character" { isCharacter = true }
            if !isCharacter {
                gameViewModel.placeBlock(at: hit.node.worldPosition)
                return
            }
        }
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        let location = gesture.location(in: arView)
        let hits = arView.hitTest(location, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.all])
        for hit in hits {
            let node = hit.node
            var current = node
            var isCharacter = false
            while current.parent != nil {
                if current.name == "character" { isCharacter = true; break }
                current = current.parent!
            }
            if current.name == "character" { isCharacter = true }
            if !isCharacter {
                gameViewModel.setTarget(worldPoint: hit.node.worldPosition)
                return
            }
        }
    }

    deinit {
        displayLink?.invalidate()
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
