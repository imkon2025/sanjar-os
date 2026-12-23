import Foundation
import GRDB

/// Every stored record. Deleting sets `deletedAt` (the trash); only purging removes a row.
public protocol Item: Codable, FetchableRecord, PersistableRecord, Identifiable, Equatable, Sendable {
    var id: String { get }
    var createdAt: Date { get set }
    var updatedAt: Date { get set }
    var deletedAt: Date? { get set }
}

public enum Priority: String, Codable, CaseIterable, Sendable { case low, medium, high, urgent
    public var rank: Int { Priority.allCases.firstIndex(of: self)! }
}
public enum TaskStatus: String, Codable, CaseIterable, Sendable { case inbox, planned, inProgress, completed, cancelled
    public var isOpen: Bool { self != .completed && self != .cancelled }
}
public enum ProjectStatus: String, Codable, CaseIterable, Sendable { case planning, active, onHold, completed, archived }
public enum ClientStatus: String, Codable, CaseIterable, Sendable { case lead, active, inactive }
public enum InteractionKind: String, Codable, CaseIterable, Sendable { case note, meeting, message, contract, service }
public enum ContentType: String, Codable, CaseIterable, Sendable { case reel, story, post, carousel, video, short }
public enum ContentStatus: String, Codable, CaseIterable, Sendable { case idea, script, readyToFilm, filming, editing, review, scheduled, published }
public enum IdeaCategory: String, Codable, CaseIterable, Sendable { case business, content, marketing, personal, product, technology, other }
public enum IdeaStatus: String, Codable, CaseIterable, Sendable { case new, analyzing, approved, inProgress, implemented, archived }
public enum MoneyKind: String, Codable, CaseIterable, Sendable {
    case income, advance, expense, payment, refund, debtToMe, debtByMe
    public var isIncoming: Bool { self == .income || self == .advance }
    public var isOutgoing: Bool { self == .expense || self == .payment || self == .refund }
    public var isDebt: Bool { self == .debtToMe || self == .debtByMe }
}
public enum Currency: String, Codable, CaseIterable, Sendable { case TJS, USD, RUB, EUR }
public enum MoneyCategory: String, Codable, CaseIterable, Sendable { case client, editing, filming, equipment, transport, food, subscription, personal, other }
public enum EventKind: String, Codable, CaseIterable, Sendable { case meeting, deadline, filming, editing, personal, reminder }

public struct Client: Item {
    public static let databaseTableName = "client"
    public var id = UUID().uuidString, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var name = "", company = "", phone = "", telegram = "", instagram = "", email = "", address = "", notes = ""
    public var since: Date?
    public var status = ClientStatus.active
    public init() {}
}

public struct Project: Item {
    public static let databaseTableName = "project"
    public var id = UUID().uuidString, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var name = "", details = "", notes = ""
    public var clientId: String?
    public var startDate: Date?, deadline: Date?
    public var budget = 0
    public var currency = Currency.TJS
    public var status = ProjectStatus.active
    public var priority = Priority.medium
    /// Optional so that backups made before these existed still decode.
    public var color: String?, icon: String?
    public init() {}
}

/// A project milestone.
public struct Stage: Item {
    public static let databaseTableName = "stage"
    public var id = UUID().uuidString, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var projectId = "", title = ""
    public var deadline: Date?
    public var done = false
    public init() {}
}

public struct TaskItem: Item {
    public static let databaseTableName = "task"
    public var id = UUID().uuidString, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var title = "", details = "", category = ""
    public var priority = Priority.medium
    public var status = TaskStatus.inbox
    public var deadline: Date?, plannedDay: Date?, remindAt: Date?, completedAt: Date?
    public var projectId: String?, clientId: String?
    public var estimatedMinutes = 0, actualMinutes = 0
    public init() {}
}

public struct Interaction: Item {
    public static let databaseTableName = "interaction"
    public var id = UUID().uuidString, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var clientId = "", text = ""
    public var date = Date()
    public var kind = InteractionKind.note
    public init() {}
}

public struct Content: Item {
    public static let databaseTableName = "content"
    public var id = UUID().uuidString, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var title = "", platform = "Instagram", idea = "", script = "", caption = "", hashtags = ""
    public var type = ContentType.reel
    public var status = ContentStatus.idea
    public var publishDate: Date?
    public var projectId: String?, clientId: String?
    public var views = 0, reach = 0, engagement = 0
    public init() {}
}

public struct Idea: Item {
    public static let databaseTableName = "idea"
    public var id = UUID().uuidString, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var title = "", details = "", tags = "", link = ""
    public var category = IdeaCategory.other
    public var priority = Priority.medium
    public var status = IdeaStatus.new
    public var favorite: Bool?
    public init() {}
}

public struct Money: Item {
    public static let databaseTableName = "money"
    public var id = UUID().uuidString, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var kind = MoneyKind.expense
    /// Minor units (dirams, cents). Never floating point.
    public var amount = 0
    public var currency = Currency.TJS
    public var category = MoneyCategory.other
    public var date = Date()
    public var note = ""
    public var projectId: String?, clientId: String?
    /// Only meaningful for debts: the debt is closed.
    public var settled = false
    public init() {}
}

public struct Event: Item {
    public static let databaseTableName = "event"
    public var id = UUID().uuidString, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var title = "", location = "", notes = ""
    public var kind = EventKind.meeting
    public var start = Date()
    public var end = Date().addingTimeInterval(3600)
    public var projectId: String?, clientId: String?
    public var remind = true
    public init() {}
}

/// Metadata of an encrypted file kept next to the database.
public struct Attachment: Item {
    public static let databaseTableName = "attachment"
    public var id = UUID().uuidString, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var ownerId = "", name = ""
    public var size = 0
    public init() {}
}
