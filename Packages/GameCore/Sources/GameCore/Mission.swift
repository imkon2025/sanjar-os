public struct Mission: Sendable {
    public enum ID: String, Codable, CaseIterable, Sendable {
        case newStage, firstMoney
    }

    public let id: ID
    /// The spots to visit, in order.
    public let steps: [Spot]
    public let money: Int
    public let experience: Int
    public var next: ID? {
        let all = ID.allCases
        let i = all.firstIndex(of: id)!
        return i + 1 < all.count ? all[i + 1] : nil
    }

    public static func with(_ id: ID) -> Mission {
        switch id {
        // Wake up, read the message, go outside, see the cafe.
        case .newStage: Mission(id: id, steps: [.phone, .roomDoor, .cafe], money: 0, experience: 20)
        // A side job: take flyers at the cafe, hand them out, come back for the pay.
        case .firstMoney: Mission(id: id, steps: [.cafe, .park, .shop, .bank, .cafe], money: 40, experience: 50)
        }
    }
}
