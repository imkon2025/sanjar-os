public struct Skills: Codable, Equatable, Sendable {
    public var business: Int
    public var creativity: Int
    public var communication: Int
    public var tech: Int

    public var total: Int { business + creativity + communication + tech }
}

/// The six playable characters. Same money, same total of skills, different strengths.
public enum Hero: String, Codable, CaseIterable, Sendable {
    case somon, farid, alisher, madina, rahim, daler

    public var skills: Skills {
        switch self {
        case .somon: Skills(business: 4, creativity: 2, communication: 3, tech: 1)
        case .farid: Skills(business: 2, creativity: 1, communication: 3, tech: 4)
        case .alisher: Skills(business: 3, creativity: 1, communication: 4, tech: 2)
        case .madina: Skills(business: 2, creativity: 4, communication: 3, tech: 1)
        case .rahim: Skills(business: 4, creativity: 1, communication: 2, tech: 3)
        case .daler: Skills(business: 1, creativity: 4, communication: 2, tech: 3)
        }
    }
}
