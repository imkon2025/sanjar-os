public struct Entry: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case start, job, food, rent }
    public var day: Int
    public var kind: Kind
    /// Positive is money in, negative is money out.
    public var amount: Int
}

public enum Outcome: Equatable, Sendable {
    case nothing
    case enteredArea(Area)
    case stepDone
    case missionDone(Mission.ID, money: Int)
    case ate
    case slept(rentPaid: Int)
    case notEnoughMoney
    case tooTired
}

/// Everything saved about one life. All rules are methods here, so they can be tested without a screen.
public struct GameState: Codable, Equatable, Sendable {
    public static let startMoney = 500
    public static let mealPrice = 6
    public static let weeklyRent = 35

    public var version = 1
    public var hero: Hero
    public var day = 1
    public var minute = 8 * 60
    public var area = Area.room
    public var position = Point(-1.6, -1.2)
    public var energy = 100.0
    public var health = 100.0
    public var mood = 70.0
    public var reputation = 0
    public var experience = 0
    public var skills: Skills
    public var ledger: [Entry]
    public var mission: Mission.ID? = .newStage
    public var step = 0
    public var completed: [Mission.ID] = []

    public init(hero: Hero) {
        self.hero = hero
        skills = hero.skills
        ledger = [Entry(day: 1, kind: .start, amount: Self.startMoney)]
    }

    public var money: Int { ledger.reduce(0) { $0 + $1.amount } }
    /// Money earned by work. The starting capital is not revenue.
    public var revenue: Int { ledger.filter { $0.kind == .job }.reduce(0) { $0 + $1.amount } }
    public var expenses: Int { -ledger.filter { $0.amount < 0 }.reduce(0) { $0 + $1.amount } }
    public var profit: Int { revenue - expenses }
    public var level: Int { 1 + experience / 100 }
    public var canRun: Bool { energy > 10 }
    public var target: Spot? { mission.flatMap { let steps = Mission.with($0).steps; return step < steps.count ? steps[step] : nil } }

    /// Time passes while walking: a game minute each real second, and energy drains faster when running.
    public mutating func walk(seconds: Double, running: Bool) {
        energy = max(0, energy - seconds * (running ? 0.45 : 0.12))
        clock += seconds
        while clock >= 1 {
            clock -= 1
            minute += 1
            if minute >= 24 * 60 {
                minute -= 24 * 60
                day += 1
            }
        }
    }
    private var clock = 0.0

    public mutating func use(_ spot: Spot) -> Outcome {
        guard spot.area == area else { return .nothing }
        let advanced = target == spot ? advance() : nil
        switch spot {
        case .roomDoor, .homeDoor:
            area = spot == .roomDoor ? .street : .room
            position = World.entry(area)
            return advanced ?? .enteredArea(area)
        case .bed:
            return advanced ?? sleep()
        case .cafe:
            // While the cafe is part of the current mission it is about work, not lunch.
            return advanced ?? eat()
        default:
            return advanced ?? .nothing
        }
    }

    private mutating func advance() -> Outcome {
        guard let id = mission else { return .nothing }
        let current = Mission.with(id)
        // Handing out flyers takes strength.
        if id == .firstMoney {
            guard energy >= 5 else { return .tooTired }
            energy -= 5
        }
        step += 1
        guard step == current.steps.count else { return .stepDone }
        completed.append(id)
        mission = current.next
        step = 0
        experience += current.experience
        mood = min(100, mood + 10)
        if current.money > 0 {
            ledger.append(Entry(day: day, kind: .job, amount: current.money))
            reputation += 1
        }
        return .missionDone(id, money: current.money)
    }

    public mutating func eat() -> Outcome {
        guard money >= Self.mealPrice else { return .notEnoughMoney }
        ledger.append(Entry(day: day, kind: .food, amount: -Self.mealPrice))
        energy = min(100, energy + 35)
        mood = min(100, mood + 5)
        return .ate
    }

    /// Sleeps until eight the next morning. Rent is due every seventh day.
    public mutating func sleep() -> Outcome {
        day += 1
        minute = 8 * 60
        energy = 100
        var rent = 0
        if (day - 1) % 7 == 0 {
            rent = min(Self.weeklyRent, max(money, 0))
            if rent > 0 { ledger.append(Entry(day: day, kind: .rent, amount: -rent)) }
            if rent < Self.weeklyRent { mood = max(0, mood - 25) }
        }
        return .slept(rentPaid: rent)
    }
}
