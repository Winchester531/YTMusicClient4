import UIKit
import ARKit
import SceneKit
import SwiftUI

final class ARViewController: ARSCNView {
    let gameViewModel: GameViewModel
    private var displayLink: CADisplayLink?
    private var lastUpdate: TimeInterval = 0

    init(gameViewModel: GameViewModel) {
        self.gameViewModel = gameViewModel
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        scene = gameViewModel.scene
        delegate = self
        automaticallyUpdatesLighting = true
        rendersContinuously = true
        isUserInteractionEnabled = true
        backgroundColor = .black

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.isLightEstimationEnabled = true
        session.run(config)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        addGestureRecognizer(tap)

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
        let location = gesture.location(in: self)
        let hits = hitTest(location, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.all])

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

        for hit in hits {
            let node = hit.node
            if node.name != "character" && node.name != "block" {
                gameViewModel.placeBlock(at: hit.node.worldPosition)
                return
            }
        }

        let screenCenter = CGPoint(x: bounds.midX, y: bounds.midY)
        let ray = raycast(from: screenCenter, direction: SCNVector3(0, 0, -1), length: 3, hitTestAgainstNodes: [], options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.all])
        if let first = ray.first {
            gameViewModel.placeBlock(at: first.node.worldPosition)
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

