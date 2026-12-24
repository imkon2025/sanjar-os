import GameCore
import SceneKit
import UIKit

/// The 3D picture of one area. It reads the same blocks and spots that the rules use.
@MainActor
final class WorldScene {
    let scene = SCNScene()
    let camera = SCNNode()
    let figure: Figure
    private(set) var area: Area
    private let ground = SCNNode()
    private let marker = SCNNode()
    private let sun = SCNNode()
    private let ambient = SCNNode()
    /// Each street building with all its parts, so it can be seen through.
    private var buildings: [(block: Block, node: SCNNode)] = []

    init(state: GameState) {
        figure = Figure(state.hero)
        area = state.area
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 52
        camera.camera?.zFar = 200
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.castsShadow = true
        sun.light?.shadowRadius = 4
        sun.light?.shadowColor = UIColor(white: 0, alpha: 0.25)
        sun.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 5, 0)
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        let ring = SCNTorus(ringRadius: 0.55, pipeRadius: 0.05)
        let glow = paint(0xF2C14A)
        glow.emission.contents = UIColor(red: 0.95, green: 0.76, blue: 0.29, alpha: 1)
        ring.materials = [glow]
        marker.geometry = ring
        marker.runAction(.repeatForever(.sequence([.moveBy(x: 0, y: 0.25, z: 0, duration: 0.7), .moveBy(x: 0, y: -0.25, z: 0, duration: 0.7)])))
        for node in [camera, sun, ambient, ground, figure, marker] { scene.rootNode.addChildNode(node) }
        build(state.area)
        figure.position = SCNVector3(state.position.x, 0, state.position.z)
    }

    func show(_ state: GameState) {
        if state.area != area {
            build(state.area)
            figure.position = SCNVector3(state.position.x, 0, state.position.z)
        }
        if let target = state.target, target.area == state.area {
            marker.isHidden = false
            marker.position = SCNVector3(target.point.x, 0.2, target.point.z)
        } else if let target = state.target {
            // The goal is in the other area: mark the door that leads there.
            let door = target.area == .street ? Spot.roomDoor : Spot.homeDoor
            marker.isHidden = false
            marker.position = SCNVector3(door.point.x, 0.2, door.point.z)
        } else {
            marker.isHidden = true
        }
        light(minute: state.minute)
    }

    /// A building between the camera and the character turns see-through.
    func fadeBuildings(from camera: GameCore.Point, to hero: GameCore.Point) {
        for (block, node) in buildings {
            let hides = (0...12).contains { i in
                let t = Double(i) / 12
                let x = camera.x + (hero.x - camera.x) * t, z = camera.z + (hero.z - camera.z) * t
                return abs(x - block.center.x) < block.width / 2 && abs(z - block.center.z) < block.depth / 2
            }
            node.opacity = hides ? 0.2 : 1
        }
    }

    private func light(minute: Int) {
        let hour = Double(minute) / 60
        // 0 at night, 1 in the middle of the day.
        let day = max(0, min(1, sin((hour - 6) / 14 * .pi) * 1.6))
        sun.light?.intensity = 150 + 750 * day
        ambient.light?.intensity = 280 + 220 * day
        scene.background.contents = UIColor(red: 0.10 + 0.66 * day, green: 0.14 + 0.72 * day, blue: 0.30 + 0.66 * day, alpha: 1)
    }

    private func box(_ width: Double, _ height: Double, _ depth: Double, _ color: UInt32, _ x: Double, _ y: Double, _ z: Double, chamfer: Double = 0.06) {
        ground.add(SCNBox(width: width, height: height, length: depth, chamferRadius: chamfer), color, at: SCNVector3(x, y, z))
    }

    private func build(_ area: Area) {
        self.area = area
        ground.childNodes.forEach { $0.removeFromParentNode() }
        buildings = []
        let half = World.halfSize(area)
        if area == .room {
            box(half * 2, 0.1, half * 2, 0xC9A27B, 0, -0.05, 0, chamfer: 0)
            box(2.4, 0.02, 1.6, 0x7F9BEA, 0, 0.01, 0.2)
            // One-sided walls: the camera looks through whichever stands in its way.
            for (angle, x, z) in [(0.0, 0.0, -half), (.pi, 0, half), (.pi / 2, -half, 0), (-.pi / 2, half, 0)] {
                let wall = ground.add(SCNPlane(width: half * 2, height: 2.6), 0xE7EDFB, at: SCNVector3(x, 1.3, z))
                wall.eulerAngles.y = Float(angle)
            }
            box(1.5, 1.1, 0.05, 0x9FC4FF, 0.2, 1.55, -half + 0.03)
            box(0.9, 1.9, 0.08, 0x8A5A38, 0, 0.95, half - 0.04)
            for block in World.blocks(.room) {
                let color: UInt32 = block.name == "bed" ? 0x315CEB : block.name == "desk" ? 0x9A6B45 : 0x6E7FA8
                box(block.width, block.height, block.depth, color, block.center.x, block.height / 2, block.center.z)
            }
            box(0.5, 0.18, 0.85, 0xFFFFFF, -2.85, 0.53, -2.5)
            box(0.16, 0.03, 0.3, 0x17213A, Spot.phone.point.x, 0.78, -2.55)
        } else {
            box(half * 2, 0.1, half * 2, 0xEEF3FF, 0, -0.05, 0, chamfer: 0)
            box(half * 2, 0.02, 3.4, 0x5B6478, 0, 0.01, 1)
            for x in stride(from: -half + 1, to: half, by: 2.4) { box(1.0, 0.02, 0.12, 0xFFFFFF, x, 0.03, 1) }
            for block in World.blocks(.street) {
                if block.name == "fountain" {
                    ground.add(SCNCylinder(radius: 1, height: 0.5), 0xB7C6E8, at: SCNVector3(block.center.x, 0.25, block.center.z))
                    ground.add(SCNCylinder(radius: 0.8, height: 0.52), 0x6FA8FF, at: SCNVector3(block.center.x, 0.27, block.center.z))
                    continue
                }
                let first = ground.childNodes.count
                let color: UInt32 = switch block.name {
                case "home": 0xE9B08A
                case "bank": 0xB9C3D9
                case "cafe": 0xD96C6C
                default: 0x58B89A
                }
                box(block.width, block.height, block.depth, color, block.center.x, block.height / 2, block.center.z, chamfer: 0.2)
                // Snow on the roof, windows and a door on the side that faces the road.
                box(block.width + 0.3, 0.2, block.depth + 0.3, 0xFFFFFF, block.center.x, block.height + 0.05, block.center.z, chamfer: 0.1)
                let front = block.center.z + (block.center.z < 0 ? block.depth / 2 : -block.depth / 2)
                box(1.1, 1.8, 0.08, 0x3A2F45, block.center.x, 0.9, front)
                for x in [-2.0, 2.0] {
                    for y in stride(from: 1.6, to: block.height - 0.4, by: 1.3) {
                        box(1.0, 0.8, 0.06, 0xFFE9A8, block.center.x + x, y, front)
                    }
                }
                let house = SCNNode()
                ground.childNodes.dropFirst(first).forEach { house.addChildNode($0) }
                ground.addChildNode(house)
                buildings.append((block, house))
            }
            for (x, z) in [(-12.0, 5.0), (-6.0, 6.0), (-12.0, 12.0), (-5.0, 12.0), (4.0, -3.0), (-4.0, -3.0), (4.0, 5.0)] {
                ground.add(SCNCylinder(radius: 0.14, height: 0.8), 0x7A5236, at: SCNVector3(x, 0.4, z))
                ground.add(SCNCone(topRadius: 0, bottomRadius: 0.75, height: 1.5), 0x2F7D5B, at: SCNVector3(x, 1.5, z))
                ground.add(SCNCone(topRadius: 0, bottomRadius: 0.35, height: 0.6), 0xFFFFFF, at: SCNVector3(x, 2.1, z))
            }
        }
    }
}
