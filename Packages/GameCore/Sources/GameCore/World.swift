public enum Area: String, Codable, CaseIterable, Sendable {
    case room, street
}

public struct Point: Codable, Equatable, Sendable {
    public var x: Double
    public var z: Double

    public init(_ x: Double, _ z: Double) {
        self.x = x
        self.z = z
    }

    public func distance(to other: Point) -> Double {
        ((x - other.x) * (x - other.x) + (z - other.z) * (z - other.z)).squareRoot()
    }
}

/// A solid block the character cannot walk through. The scene draws the same rectangle.
public struct Block: Sendable {
    public let name: String
    public let center: Point
    public let width: Double
    public let depth: Double
    public let height: Double

    func contains(_ p: Point, margin: Double) -> Bool {
        abs(p.x - center.x) < width / 2 + margin && abs(p.z - center.z) < depth / 2 + margin
    }
}

/// Something the character can act on when standing close.
public enum Spot: String, CaseIterable, Sendable {
    case bed, phone, roomDoor, homeDoor, cafe, shop, park, bank

    public var area: Area {
        switch self {
        case .bed, .phone, .roomDoor: .room
        default: .street
        }
    }

    public var point: Point {
        switch self {
        case .bed: Point(-2.0, -1.6)
        case .phone: Point(2.0, -2.0)
        case .roomDoor: Point(0, 2.6)
        case .homeDoor: Point(-9, -5.4)
        case .cafe: Point(8, -5.4)
        case .shop: Point(10, 6.4)
        case .park: Point(-9, 7)
        case .bank: Point(0, -7.4)
        }
    }

    public static let reach = 1.4
}

public enum World {
    public static func halfSize(_ area: Area) -> Double { area == .room ? 3.2 : 14 }

    public static func blocks(_ area: Area) -> [Block] {
        switch area {
        case .room:
            [Block(name: "bed", center: Point(-2.3, -2.5), width: 1.6, depth: 1.0, height: 0.45),
             Block(name: "desk", center: Point(2.2, -2.7), width: 1.5, depth: 0.7, height: 0.75),
             Block(name: "wardrobe", center: Point(-2.8, 1.2), width: 0.7, depth: 1.4, height: 1.9)]
        case .street:
            [Block(name: "home", center: Point(-9, -9), width: 6, depth: 5, height: 5),
             Block(name: "bank", center: Point(0, -11), width: 6, depth: 5, height: 4),
             Block(name: "cafe", center: Point(8, -9), width: 6, depth: 5, height: 3),
             Block(name: "shop", center: Point(10, 10), width: 6, depth: 5, height: 3.4),
             Block(name: "fountain", center: Point(-9, 10), width: 2, depth: 2, height: 0.8)]
        }
    }

    /// Where the character appears after entering an area.
    public static func entry(_ area: Area) -> Point {
        area == .room ? Point(0, 1.6) : Point(-9, -4.2)
    }

    public static func nearestSpot(to point: Point, in area: Area) -> Spot? {
        Spot.allCases
            .filter { $0.area == area && $0.point.distance(to: point) <= Spot.reach }
            .min { $0.point.distance(to: point) < $1.point.distance(to: point) }
    }

    /// Moves within the walls, sliding along a block instead of stopping dead.
    public static func move(from: Point, dx: Double, dz: Double, in area: Area, radius: Double = 0.3) -> Point {
        let limit = halfSize(area) - radius
        var next = from
        for step in [(dx, 0.0), (0.0, dz)] {
            let candidate = Point(min(max(next.x + step.0, -limit), limit), min(max(next.z + step.1, -limit), limit))
            if !blocks(area).contains(where: { $0.contains(candidate, margin: radius) }) { next = candidate }
        }
        return next
    }
}
