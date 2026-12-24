import Foundation
import XCTest
@testable import GameCore

final class ModelTests: XCTestCase {
    private var folder: URL {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        return url.appendingPathComponent("App/Resources/Models")
    }

    func testEveryCharacterFileLoadsAndStandsOnTheGround() throws {
        for name in ["male_casual", "male_longsleeve", "male_shirt", "male_suit", "female_casual"] {
            let model = try Model(glb: Data(contentsOf: folder.appendingPathComponent(name + ".glb")))
            for clip in ["Idle", "Walk", "Run", "Clapping"] { XCTAssertNotNil(model.clip(clip), "\(name) \(clip)") }
            let world = model.worldMatrices(model.pose(model.clip("Idle"), at: 0))
            let points = model.parts.flatMap { model.skinned($0, world: world) }
            let low = points.map(\.y).min()!, high = points.map(\.y).max()!
            XCTAssertEqual(low, 0, accuracy: 0.15, name)
            XCTAssertGreaterThan(high - low, 1, name)
            XCTAssertLessThan(high - low, 5, name)
            // Optional picture of the poses, for a person to look at while developing.
            if let out = ProcessInfo.processInfo.environment["DUMP"] {
                var lines = [String]()
                for (clip, time) in [("Idle", 0.0), ("Walk", 0.3), ("Run", 0.2), ("Clapping", 0.4)] {
                    let world = model.worldMatrices(model.pose(model.clip(clip), at: Float(time)))
                    for part in model.parts {
                        let p = model.skinned(part, world: world)
                        for t in Swift.stride(from: 0, to: part.triangles.count, by: 3) {
                            let v = (0..<3).map { p[Int(part.triangles[t + $0])] }
                            lines.append("\(clip) \(part.material) \(part.color.x) \(part.color.y) \(part.color.z) " + v.map { "\($0.x) \($0.y) \($0.z)" }.joined(separator: " "))
                        }
                    }
                }
                try lines.joined(separator: "\n").write(toFile: out + "/" + name + ".txt", atomically: true, encoding: .utf8)
            }
        }
    }

    func testRubbishIsRejected() {
        XCTAssertThrowsError(try Model(glb: Data("not a model".utf8)))
        XCTAssertThrowsError(try Model(glb: Data()))
    }
}
