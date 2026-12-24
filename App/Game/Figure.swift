import GameCore
import SceneKit
import UIKit

func paint(_ hex: UInt32) -> SCNMaterial {
    let material = SCNMaterial()
    material.lightingModel = .physicallyBased
    material.diffuse.contents = UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                                        blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    material.roughness.contents = 0.75
    return material
}

extension SCNNode {
    @discardableResult
    func add(_ geometry: SCNGeometry, _ color: UInt32, at position: SCNVector3) -> SCNNode {
        geometry.materials = [paint(color)]
        let node = SCNNode(geometry: geometry)
        node.position = position
        addChildNode(node)
        return node
    }
}

/// A temporary character built from simple shapes, until rigged 3D models are added.
/// It faces +z, stands on y = 0 and is about 1.6 units tall.
final class Figure: SCNNode {
    private let body = SCNNode()
    private var legs: [SCNNode] = []
    private var arms: [SCNNode] = []
    private var phase = 0.0

    init(_ hero: Hero) {
        super.init()
        let look: (skin: UInt32, hair: UInt32, shirt: UInt32, trousers: UInt32) = switch hero {
        case .somon: (0xF1C7A1, 0x2B1D16, 0x315CEB, 0x23304F)
        case .farid: (0xE9BD95, 0x17110E, 0x2F8F7A, 0x39414D)
        case .alisher: (0xF4CDAA, 0x5A3520, 0xE8913A, 0x2D3A55)
        case .madina: (0xF5CFB2, 0x2A1712, 0xB45C9C, 0x3B3157)
        case .rahim: (0xD9A87F, 0x101010, 0x4A5568, 0x1F2430)
        case .daler: (0xEFC39C, 0x7A4A28, 0xD2475A, 0x2C3E63)
        }
        addChildNode(body)
        for side in [-0.11, 0.11] {
            let hip = SCNNode()
            hip.position = SCNVector3(side, 0.62, 0)
            hip.add(SCNCapsule(capRadius: 0.085, height: 0.62), look.trousers, at: SCNVector3(0, -0.3, 0))
            hip.add(SCNBox(width: 0.17, height: 0.09, length: 0.26, chamferRadius: 0.04), 0xFFFFFF, at: SCNVector3(0, -0.58, 0.05))
            body.addChildNode(hip)
            legs.append(hip)
        }
        body.add(SCNBox(width: 0.44, height: 0.48, length: 0.26, chamferRadius: 0.12), look.shirt, at: SCNVector3(0, 0.84, 0))
        for side in [-0.29, 0.29] {
            let shoulder = SCNNode()
            shoulder.position = SCNVector3(side, 1.02, 0)
            shoulder.add(SCNCapsule(capRadius: 0.065, height: 0.46), look.shirt, at: SCNVector3(0, -0.19, 0))
            shoulder.add(SCNSphere(radius: 0.065), look.skin, at: SCNVector3(0, -0.45, 0))
            body.addChildNode(shoulder)
            arms.append(shoulder)
        }
        // A large head gives the cartoon proportions.
        let head = SCNNode()
        head.position = SCNVector3(0, 1.34, 0)
        head.add(SCNSphere(radius: 0.25), look.skin, at: SCNVector3Zero)
        for side in [-0.085, 0.085] {
            head.add(SCNSphere(radius: 0.043), 0xFFFFFF, at: SCNVector3(side, 0.02, 0.215))
            head.add(SCNSphere(radius: 0.022), 0x1B1F2A, at: SCNVector3(side, 0.02, 0.255))
            head.add(SCNBox(width: 0.09, height: 0.018, length: 0.02, chamferRadius: 0.008), look.hair, at: SCNVector3(side, 0.09, 0.235))
        }
        head.add(SCNBox(width: 0.1, height: 0.022, length: 0.02, chamferRadius: 0.01), 0xB5555A, at: SCNVector3(0, -0.1, 0.228))
        let hair = head.add(SCNSphere(radius: 0.265), look.hair, at: SCNVector3(0, 0.055, -0.045))
        hair.scale = SCNVector3(1.02, 0.95, 0.98)
        if hero == .madina {
            head.add(SCNCapsule(capRadius: 0.14, height: 0.52), look.hair, at: SCNVector3(0, -0.1, -0.17))
        }
        if hero == .daler || hero == .alisher {
            head.add(SCNSphere(radius: 0.11), look.hair, at: SCNVector3(0.03, 0.27, 0.07))
        }
        if hero == .rahim {
            head.add(SCNBox(width: 0.25, height: 0.075, length: 0.07, chamferRadius: 0.035), look.hair, at: SCNVector3(0, -0.165, 0.18))
        }
        body.addChildNode(head)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Idle breathing, walking and running, by speed from 0 to about 4 units a second.
    func animate(seconds: Double, speed: Double) {
        phase += seconds * (speed > 0.1 ? 3 + speed * 2.2 : 2)
        let swing = Float(speed > 0.1 ? sin(phase) * min(0.35 + speed * 0.18, 1.0) : 0)
        legs[0].eulerAngles.x = swing
        legs[1].eulerAngles.x = -swing
        arms[0].eulerAngles.x = -swing
        arms[1].eulerAngles.x = swing
        body.position.y = Float(speed > 0.1 ? abs(sin(phase)) * 0.05 : sin(phase) * 0.012)
        body.eulerAngles.x = Float(speed > 3 ? 0.16 : 0)
    }
}
