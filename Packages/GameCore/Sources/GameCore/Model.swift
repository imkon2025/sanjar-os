import Foundation

/// A small reader for the binary glTF files the characters come in: skinned meshes, a skeleton and its clips.
/// It reads only what those files use.
public struct Matrix: Equatable, Sendable {
    /// Column-major, the way glTF stores it.
    public var m: [Float]

    public static let identity = Matrix(m: [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1])

    public init(m: [Float]) { self.m = m }

    public init(translation t: SIMD3<Float>, rotation q: SIMD4<Float>, scale s: SIMD3<Float>) {
        let (x, y, z, w) = (q.x, q.y, q.z, q.w)
        m = [(1 - 2 * (y * y + z * z)) * s.x, (2 * (x * y + w * z)) * s.x, (2 * (x * z - w * y)) * s.x, 0,
             (2 * (x * y - w * z)) * s.y, (1 - 2 * (x * x + z * z)) * s.y, (2 * (y * z + w * x)) * s.y, 0,
             (2 * (x * z + w * y)) * s.z, (2 * (y * z - w * x)) * s.z, (1 - 2 * (x * x + y * y)) * s.z, 0,
             t.x, t.y, t.z, 1]
    }

    public static func * (a: Matrix, b: Matrix) -> Matrix {
        var r = [Float](repeating: 0, count: 16)
        for column in 0..<4 {
            for row in 0..<4 {
                var sum: Float = 0
                for k in 0..<4 { sum += a.m[k * 4 + row] * b.m[column * 4 + k] }
                r[column * 4 + row] = sum
            }
        }
        return Matrix(m: r)
    }

    public func apply(_ p: SIMD3<Float>) -> SIMD3<Float> {
        SIMD3(m[0] * p.x + m[4] * p.y + m[8] * p.z + m[12],
              m[1] * p.x + m[5] * p.y + m[9] * p.z + m[13],
              m[2] * p.x + m[6] * p.y + m[10] * p.z + m[14])
    }
}

public struct Pose: Equatable, Sendable {
    public var translation: SIMD3<Float>
    public var rotation: SIMD4<Float>
    public var scale: SIMD3<Float>

    public var matrix: Matrix { Matrix(translation: translation, rotation: rotation, scale: scale) }
}

public struct Model: Sendable {
    public struct Node: Sendable {
        public let name: String
        public let children: [Int]
        public let rest: Pose
    }

    public struct Part: Sendable {
        public let material: String
        /// Linear colour, as stored in the file.
        public let color: SIMD3<Float>
        public let positions: [SIMD3<Float>]
        public let normals: [SIMD3<Float>]
        /// Four per vertex: indices into `joints` and their weights.
        public let jointIndices: [UInt16]
        public let weights: [Float]
        public let triangles: [UInt16]
    }

    public struct Channel: Sendable {
        public enum Path: String, Sendable { case translation, rotation, scale }
        let node: Int
        let path: Path
        let step: Bool
        let times: [Float]
        let values: [Float]
    }

    public struct Clip: Sendable {
        public let name: String
        public let duration: Float
        let channels: [Channel]
    }

    public let nodes: [Node]
    public let roots: [Int]
    public let parts: [Part]
    public let joints: [Int]
    public let inverseBind: [Matrix]
    public let clips: [Clip]

    public func clip(_ name: String) -> Clip? { clips.first { $0.name.hasSuffix("_" + name) } }

    /// Every node's local pose at a moment of a clip, which repeats.
    public func pose(_ clip: Clip?, at time: Float) -> [Pose] {
        var poses = nodes.map(\.rest)
        guard let clip, clip.duration > 0 else { return poses }
        let t = time.truncatingRemainder(dividingBy: clip.duration)
        for channel in clip.channels {
            let width = channel.path == .rotation ? 4 : 3
            var next = 0
            while next < channel.times.count && channel.times[next] <= t { next += 1 }
            let a = max(0, next - 1), b = min(channel.times.count - 1, next)
            var f: Float = 0
            if !channel.step && b != a { f = (t - channel.times[a]) / (channel.times[b] - channel.times[a]) }
            var v = [Float](repeating: 0, count: width)
            // A rotation and its negation are the same turn: blend the short way round.
            var sign: Float = 1
            if width == 4 {
                var dot: Float = 0
                for i in 0..<4 { dot += channel.values[a * 4 + i] * channel.values[b * 4 + i] }
                if dot < 0 { sign = -1 }
            }
            for i in 0..<width { v[i] = channel.values[a * width + i] * (1 - f) + sign * channel.values[b * width + i] * f }
            switch channel.path {
            case .translation: poses[channel.node].translation = SIMD3(v[0], v[1], v[2])
            case .scale: poses[channel.node].scale = SIMD3(v[0], v[1], v[2])
            case .rotation:
                let length = (v[0] * v[0] + v[1] * v[1] + v[2] * v[2] + v[3] * v[3]).squareRoot()
                poses[channel.node].rotation = SIMD4(v[0], v[1], v[2], v[3]) / max(length, 0.0001)
            }
        }
        return poses
    }

    public func worldMatrices(_ poses: [Pose]) -> [Matrix] {
        var world = [Matrix](repeating: .identity, count: nodes.count)
        func visit(_ i: Int, _ parent: Matrix) {
            world[i] = parent * poses[i].matrix
            nodes[i].children.forEach { visit($0, world[i]) }
        }
        roots.forEach { visit($0, .identity) }
        return world
    }

    /// The vertices of one part as they stand in a pose. The screen lets the GPU do this; tests use it.
    public func skinned(_ part: Part, world: [Matrix]) -> [SIMD3<Float>] {
        let bones = zip(joints, inverseBind).map { world[$0] * $1 }
        return part.positions.indices.map { v in
            var p = SIMD3<Float>()
            for i in 0..<4 where part.weights[v * 4 + i] > 0 {
                p += bones[Int(part.jointIndices[v * 4 + i])].apply(part.positions[v]) * part.weights[v * 4 + i]
            }
            return p
        }
    }
}

// MARK: - Reading

private struct File: Decodable {
    struct Accessor: Decodable { let bufferView: Int; let byteOffset: Int?; let componentType: Int; let count: Int; let type: String; let normalized: Bool? }
    struct View: Decodable { let byteOffset: Int?; let byteStride: Int? }
    struct Node: Decodable { let name: String?; let children: [Int]?; let translation: [Float]?; let rotation: [Float]?; let scale: [Float]? }
    struct Primitive: Decodable { let attributes: [String: Int]; let indices: Int?; let material: Int? }
    struct Mesh: Decodable { let primitives: [Primitive] }
    struct Material: Decodable {
        struct PBR: Decodable { let baseColorFactor: [Float]? }
        let name: String?
        let pbrMetallicRoughness: PBR?
    }
    struct Skin: Decodable { let joints: [Int]; let inverseBindMatrices: Int }
    struct Animation: Decodable {
        struct Channel: Decodable {
            struct Target: Decodable { let node: Int; let path: String }
            let sampler: Int
            let target: Target
        }
        struct Sampler: Decodable { let input: Int; let output: Int; let interpolation: String? }
        let name: String
        let channels: [Channel]
        let samplers: [Sampler]
    }
    struct Scene: Decodable { let nodes: [Int] }

    let accessors: [Accessor]
    let bufferViews: [View]
    let nodes: [Node]
    let meshes: [Mesh]
    let materials: [Material]
    let skins: [Skin]
    let animations: [Animation]
    let scenes: [Scene]
}

extension Model {
    public enum Failure: Error { case notAModel }

    public init(glb data: Data) throws {
        let bytes = [UInt8](data)
        func word(_ at: Int) throws -> Int {
            guard at >= 0, at + 4 <= bytes.count else { throw Failure.notAModel }
            return Int(bytes[at]) | Int(bytes[at + 1]) << 8 | Int(bytes[at + 2]) << 16 | Int(bytes[at + 3]) << 24
        }
        guard try word(0) == 0x46546C67 else { throw Failure.notAModel }
        let jsonLength = try word(12)
        guard 20 + jsonLength + 8 <= bytes.count else { throw Failure.notAModel }
        let file = try JSONDecoder().decode(File.self, from: Data(bytes[20..<20 + jsonLength]))
        let binary = 20 + jsonLength + 8

        /// All numbers of an accessor, converted to Float. Normalised integers become 0...1.
        func numbers(_ index: Int) throws -> [Float] {
            let a = file.accessors[index], view = file.bufferViews[a.bufferView]
            let parts = ["SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16][a.type] ?? 0
            let size = [5121: 1, 5123: 2, 5125: 4, 5126: 4][a.componentType] ?? 0
            guard parts > 0, size > 0 else { throw Failure.notAModel }
            let stride = view.byteStride ?? parts * size
            let start = binary + (view.byteOffset ?? 0) + (a.byteOffset ?? 0)
            guard start + stride * (a.count - 1) + parts * size <= bytes.count else { throw Failure.notAModel }
            var result = [Float]()
            result.reserveCapacity(a.count * parts)
            for row in 0..<a.count {
                for column in 0..<parts {
                    let at = start + row * stride + column * size
                    var raw: UInt32 = 0
                    for b in 0..<size { raw |= UInt32(bytes[at + b]) << (8 * b) }
                    if a.componentType == 5126 {
                        result.append(Float(bitPattern: raw))
                    } else {
                        let scale: Float = a.normalized == true ? (size == 1 ? 255 : 65535) : 1
                        result.append(Float(raw) / scale)
                    }
                }
            }
            return result
        }
        func triples(_ index: Int) throws -> [SIMD3<Float>] {
            let n = try numbers(index)
            return Swift.stride(from: 0, to: n.count, by: 3).map { SIMD3(n[$0], n[$0 + 1], n[$0 + 2]) }
        }

        nodes = file.nodes.map { n in
            Node(name: n.name ?? "", children: n.children ?? [],
                 rest: Pose(translation: n.translation.map { SIMD3($0[0], $0[1], $0[2]) } ?? .zero,
                            rotation: n.rotation.map { SIMD4($0[0], $0[1], $0[2], $0[3]) } ?? SIMD4(0, 0, 0, 1),
                            scale: n.scale.map { SIMD3($0[0], $0[1], $0[2]) } ?? SIMD3(1, 1, 1)))
        }
        roots = file.scenes.first?.nodes ?? []
        guard let skin = file.skins.first else { throw Failure.notAModel }
        joints = skin.joints
        let matrices = try numbers(skin.inverseBindMatrices)
        inverseBind = skin.joints.indices.map { Matrix(m: Array(matrices[$0 * 16..<$0 * 16 + 16])) }
        parts = try file.meshes.flatMap(\.primitives).map { p in
            guard let position = p.attributes["POSITION"], let normal = p.attributes["NORMAL"],
                  let joint = p.attributes["JOINTS_0"], let weight = p.attributes["WEIGHTS_0"],
                  let indices = p.indices, let material = p.material else { throw Failure.notAModel }
            let color = file.materials[material].pbrMetallicRoughness?.baseColorFactor ?? [1, 1, 1, 1]
            return Part(material: file.materials[material].name ?? "", color: SIMD3(color[0], color[1], color[2]),
                        positions: try triples(position), normals: try triples(normal),
                        jointIndices: try numbers(joint).map { UInt16($0) }, weights: try numbers(weight),
                        triangles: try numbers(indices).map { UInt16($0) })
        }
        clips = try file.animations.map { animation in
            var duration: Float = 0
            let channels: [Channel] = try animation.channels.compactMap { c in
                guard let path = Channel.Path(rawValue: c.target.path) else { return nil }
                let sampler = animation.samplers[c.sampler]
                let times = try numbers(sampler.input)
                duration = max(duration, times.last ?? 0)
                return Channel(node: c.target.node, path: path, step: sampler.interpolation == "STEP", times: times, values: try numbers(sampler.output))
            }
            return Clip(name: animation.name, duration: duration, channels: channels)
        }
    }
}
