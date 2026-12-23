import Foundation
import GRDB

enum Schema {
    /// Released migrations are never edited. Add a new one instead.
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            func table(_ name: String, text: [String] = [], integer: [String] = [], date: [String] = []) throws {
                try db.create(table: name) { t in
                    t.primaryKey("id", .text)
                    t.column("createdAt", .datetime).notNull()
                    t.column("updatedAt", .datetime).notNull()
                    t.column("deletedAt", .datetime)
                    for column in text { t.column(column, .text) }
                    for column in integer { t.column(column, .integer) }
                    for column in date { t.column(column, .datetime) }
                }
            }
            try table("client", text: ["name", "company", "phone", "telegram", "instagram", "email", "address", "notes", "status"], date: ["since"])
            try table("project", text: ["name", "details", "notes", "clientId", "currency", "status", "priority"], integer: ["budget"], date: ["startDate", "deadline"])
            try table("stage", text: ["projectId", "title"], integer: ["done"], date: ["deadline"])
            try table("task", text: ["title", "details", "category", "priority", "status", "projectId", "clientId"], integer: ["estimatedMinutes", "actualMinutes"], date: ["deadline", "plannedDay", "remindAt", "completedAt"])
            try table("interaction", text: ["clientId", "text", "kind"], date: ["date"])
            try table("content", text: ["title", "platform", "idea", "script", "caption", "hashtags", "type", "status", "projectId", "clientId"], integer: ["views", "reach", "engagement"], date: ["publishDate"])
            try table("idea", text: ["title", "details", "tags", "link", "category", "priority", "status"])
            try table("money", text: ["kind", "currency", "category", "note", "projectId", "clientId"], integer: ["amount", "settled"], date: ["date"])
            try table("event", text: ["title", "location", "notes", "kind", "projectId", "clientId"], integer: ["remind"], date: ["start", "end"])
            try table("attachment", text: ["ownerId", "name"], integer: ["size"])
        }
        migrator.registerMigration("v2") { db in
            try db.create(table: "profile") { t in
                t.primaryKey("id", .text)
                t.column("createdAt", .datetime).notNull()
                t.column("updatedAt", .datetime).notNull()
                t.column("deletedAt", .datetime)
                for column in ["name", "job", "about", "phone", "telegram", "instagram", "email"] { t.column(column, .text) }
                t.column("photo", .blob)
            }
        }
        migrator.registerMigration("v3") { db in
            try db.alter(table: "project") { t in
                t.add(column: "color", .text)
                t.add(column: "icon", .text)
            }
            try db.alter(table: "idea") { $0.add(column: "favorite", .integer) }
            try db.create(table: "habit") { t in
                t.primaryKey("id", .text)
                t.column("createdAt", .datetime).notNull()
                t.column("updatedAt", .datetime).notNull()
                t.column("deletedAt", .datetime)
                t.column("title", .text)
                t.column("goal", .text)
                t.column("days", .text)
                t.column("remindAt", .datetime)
            }
        }
        return migrator
    }
}
