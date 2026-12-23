import Foundation
import GRDB

/// The whole content of the database, including trashed rows. Also the payload of a backup.
public struct Dataset: Codable, Sendable {
    public var clients: [Client] = []
    public var projects: [Project] = []
    public var stages: [Stage] = []
    public var tasks: [TaskItem] = []
    public var interactions: [Interaction] = []
    public var contents: [Content] = []
    public var ideas: [Idea] = []
    public var money: [Money] = []
    public var events: [Event] = []
    public var attachments: [Attachment] = []
    /// Optional so that backups and snapshots made before profiles existed still decode.
    public var profiles: [Profile]?
    public var habits: [Habit]?
    public init() {}

    public var profile: Profile? { profiles?.first }

    /// When the oldest record that still exists was made.
    public var firstRecord: Date? {
        (tasks.map(\.createdAt) + projects.map(\.createdAt) + clients.map(\.createdAt) + contents.map(\.createdAt)
            + ideas.map(\.createdAt) + money.map(\.createdAt) + events.map(\.createdAt) + (habits ?? []).map(\.createdAt)).min()
    }

    /// Rows that are not in the trash.
    public var live: Dataset {
        var d = Dataset()
        d.clients = clients.filter { $0.deletedAt == nil }
        d.projects = projects.filter { $0.deletedAt == nil }
        d.stages = stages.filter { $0.deletedAt == nil }
        d.tasks = tasks.filter { $0.deletedAt == nil }
        d.interactions = interactions.filter { $0.deletedAt == nil }
        d.contents = contents.filter { $0.deletedAt == nil }
        d.ideas = ideas.filter { $0.deletedAt == nil }
        d.money = money.filter { $0.deletedAt == nil }
        d.events = events.filter { $0.deletedAt == nil }
        d.attachments = attachments.filter { $0.deletedAt == nil }
        d.profiles = profiles
        d.habits = habits?.filter { $0.deletedAt == nil }
        return d
    }

    public var count: Int {
        clients.count + projects.count + stages.count + tasks.count + interactions.count
            + contents.count + ideas.count + money.count + events.count + attachments.count
            + (profiles?.count ?? 0) + (habits?.count ?? 0)
    }
}

public final class Store {
    public enum Failure: Error, Equatable { case corrupted }

    private let db: DatabasePool

    public init(url: URL, key: Data) throws {
        db = try EncryptedDatabase.open(at: url, key: key)
        let check = try db.read { try String.fetchOne($0, sql: "PRAGMA quick_check") }
        guard check == "ok" else { throw Failure.corrupted }
        try Schema.migrator.migrate(db)
    }

    public func close() throws { try db.close() }

    public func load() throws -> Dataset {
        try db.read { db in
            var d = Dataset()
            d.clients = try Client.fetchAll(db)
            d.projects = try Project.fetchAll(db)
            d.stages = try Stage.fetchAll(db)
            d.tasks = try TaskItem.fetchAll(db)
            d.interactions = try Interaction.fetchAll(db)
            d.contents = try Content.fetchAll(db)
            d.ideas = try Idea.fetchAll(db)
            d.money = try Money.fetchAll(db)
            d.events = try Event.fetchAll(db)
            d.attachments = try Attachment.fetchAll(db)
            d.profiles = try Profile.fetchAll(db)
            d.habits = try Habit.fetchAll(db)
            return d
        }
    }

    public func save<T: Item>(_ item: T) throws {
        var copy = item
        copy.updatedAt = Date()
        try db.write { try copy.save($0) }
    }

    public func trash<T: Item>(_ item: T) throws {
        var copy = item
        copy.deletedAt = Date()
        try save(copy)
    }

    public func restore<T: Item>(_ item: T) throws {
        var copy = item
        copy.deletedAt = nil
        try save(copy)
    }

    /// Removes a row for good, along with rows owned by it. Returns ids of attachment files to delete.
    @discardableResult
    public func purge<T: Item>(_ item: T) throws -> [String] {
        try db.write { db in
            let id = item.id
            let files = try String.fetchAll(db, sql: "SELECT id FROM attachment WHERE ownerId = ? OR id = ?", arguments: [id, id])
            _ = try item.delete(db)
            try db.execute(sql: "DELETE FROM attachment WHERE ownerId = ?", arguments: [id])
            try db.execute(sql: "DELETE FROM stage WHERE projectId = ?", arguments: [id])
            try db.execute(sql: "DELETE FROM interaction WHERE clientId = ?", arguments: [id])
            for table in ["task", "content", "money", "event"] {
                try db.execute(sql: "UPDATE \(table) SET projectId = NULL WHERE projectId = ?", arguments: [id])
                try db.execute(sql: "UPDATE \(table) SET clientId = NULL WHERE clientId = ?", arguments: [id])
            }
            try db.execute(sql: "UPDATE project SET clientId = NULL WHERE clientId = ?", arguments: [id])
            return files
        }
    }

    /// Replaces everything in one transaction: it either fully succeeds or changes nothing.
    public func replaceAll(with data: Dataset) throws {
        try db.write { db in
            func replace<T: Item>(_ rows: [T]) throws {
                _ = try T.deleteAll(db)
                for row in rows { try row.insert(db) }
            }
            try replace(data.clients)
            try replace(data.projects)
            try replace(data.stages)
            try replace(data.tasks)
            try replace(data.interactions)
            try replace(data.contents)
            try replace(data.ideas)
            try replace(data.money)
            try replace(data.events)
            try replace(data.attachments)
            // Data from before profiles existed keeps the current one.
            if let profiles = data.profiles { try replace(profiles) }
            // A backup from before habits has none: restoring it means none.
            try replace(data.habits ?? [])
        }
    }
}
