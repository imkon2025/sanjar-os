import GameCore
import SceneKit
import UIKit

func paint(_ hex: UInt32) -> SCNMaterial {
    paint(UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1))
}

func paint(_ color: UIColor) -> SCNMaterial {
    let material = SCNMaterial()
    material.lightingModel = .physicallyBased
    material.diffuse.contents = color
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

private struct Look {
    let file: String
    /// Colours by the material name in the model; anything not listed keeps the model's own.
    let colors: [String: UInt32]

    static func of(_ hero: Hero) -> Look {
        func look(_ file: String, skin: UInt32, hair: UInt32, shirt: UInt32? = nil, pants: UInt32? = nil) -> Look {
            var colors: [String: UInt32] = ["Skin": skin, "Hair": hair, "HairBase": hair]
            colors["Shirt"] = shirt
            colors["Pants"] = pants
            return Look(file: file, colors: colors)
        }
        return switch hero {
        case .somon: look("male_casual", skin: 0xE8B48C, hair: 0x2B1D16, shirt: 0x315CEB, pants: 0x23304F)
        case .farid: look("male_longsleeve", skin: 0xDDA77C, hair: 0x17110E, shirt: 0x2F8F7A, pants: 0x39414D)
        case .alisher: look("male_shirt", skin: 0xECBB94, hair: 0x5A3520)
        case .madina: look("female_casual", skin: 0xEFC2A0, hair: 0x2A1712, shirt: 0xB45C9C, pants: 0x3B3157)
        case .rahim: look("male_suit", skin: 0xC8956C, hair: 0x141010)
        case .daler: look("male_longsleeve", skin: 0xE6B28A, hair: 0x8A5A30, shirt: 0xD2475A, pants: 0x2C3E63)
        }
    }
}

/// A rigged character. It faces +z, stands on y = 0 and is about 1.65 units tall.
final class Figure: SCNNode {
    private static var cache: [String: (model: Model, height: Float)] = [:]

    private var model: Model?
    private var bones: [SCNNode] = []
    private var time: Float = 0
    private var cheering: Float = 0

    init(_ hero: Hero) {
        super.init()
        let look = Look.of(hero)
        guard let loaded = Figure.load(look.file) else { return }
        let model = loaded.model
        self.model = model
        let rig = SCNNode()
        let scale = 1.65 / loaded.height
        rig.scale = SCNVector3(scale, scale, scale)
        addChildNode(rig)

        bones = model.nodes.map { _ in SCNNode() }
        for (i, node) in model.nodes.enumerated() { node.children.forEach { bones[i].addChildNode(bones[$0]) } }
        model.roots.forEach { rig.addChildNode(bones[$0]) }
        show("Idle", at: 0)

        let joints = model.joints.map { bones[$0] }
        let binds = model.inverseBind.map { matrix -> NSValue in
            let m = matrix.m
            return NSValue(scnMatrix4: SCNMatrix4(m11: m[0], m12: m[1], m13: m[2], m14: m[3], m21: m[4], m22: m[5], m23: m[6], m24: m[7],
                                                  m31: m[8], m32: m[9], m33: m[10], m34: m[11], m41: m[12], m42: m[13], m43: m[14], m44: m[15]))
        }
        for part in model.parts {
            let geometry = SCNGeometry(
                sources: [SCNGeometrySource(vertices: part.positions.map { SCNVector3($0.x, $0.y, $0.z) }),
                          SCNGeometrySource(normals: part.normals.map { SCNVector3($0.x, $0.y, $0.z) })],
                elements: [SCNGeometryElement(indices: part.triangles, primitiveType: .triangles)])
            let linear = CGColor(colorSpace: CGColorSpace(name: CGColorSpace.linearSRGB)!,
                                 components: [CGFloat(part.color.x), CGFloat(part.color.y), CGFloat(part.color.z), 1])!
            geometry.materials = [look.colors[part.material].map { paint($0) } ?? paint(UIColor(cgColor: linear))]
            let count = part.positions.count
            let weights = SCNGeometrySource(data: part.weights.withUnsafeBytes { Data($0) }, semantic: .boneWeights, vectorCount: count,
                                            usesFloatComponents: true, componentsPerVector: 4, bytesPerComponent: 4, dataOffset: 0, dataStride: 16)
            let indices = SCNGeometrySource(data: part.jointIndices.withUnsafeBytes { Data($0) }, semantic: .boneIndices, vectorCount: count,
                                            usesFloatComponents: false, componentsPerVector: 4, bytesPerComponent: 2, dataOffset: 0, dataStride: 8)
            let node = SCNNode(geometry: geometry)
            let skinner = SCNSkinner(baseGeometry: geometry, bones: joints, boneInverseBindTransforms: binds, boneWeights: weights, boneIndices: indices)
            skinner.skeleton = rig
            node.skinner = skinner
            rig.addChildNode(node)
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private static func load(_ file: String) -> (model: Model, height: Float)? {
        if let known = cache[file] { return known }
        guard let url = Bundle.main.url(forResource: file, withExtension: "glb"),
              let data = try? Data(contentsOf: url), let model = try? Model(glb: data) else { return nil }
        let world = model.worldMatrices(model.pose(model.clip("Idle"), at: 0))
        let top = model.parts.flatMap { model.skinned($0, world: world) }.map(\.y).max() ?? 1
        cache[file] = (model, top)
        return cache[file]
    }

    /// Puts the skeleton where a clip has it at a moment.
    func show(_ clip: String, at time: Float) {
        guard let model else { return }
        for (i, pose) in model.pose(model.clip(clip), at: time).enumerated() where i < bones.count {
            bones[i].simdPosition = pose.translation
            bones[i].simdOrientation = simd_quatf(vector: pose.rotation)
            bones[i].simdScale = pose.scale
        }
    }

    func cheer() { cheering = model?.clip("Clapping")?.duration ?? 0 }

    /// Idle, walking or running, by speed from 0 to about 4 units a second.
    func animate(seconds: Double, speed: Double) {
        if speed > 0.1 { cheering = 0 }
        if cheering > 0 {
            show("Clapping", at: (model?.clip("Clapping")?.duration ?? 0) - cheering)
            cheering -= Float(seconds)
            return
        }
        // The step rate follows the ground speed, so the feet do not slide much.
        time += Float(seconds * (speed > 3 ? speed / 3.6 : speed > 0.1 ? speed / 1.5 : 1))
        show(speed > 3 ? "Run" : speed > 0.1 ? "Walk" : "Idle", at: time)
    }
}
