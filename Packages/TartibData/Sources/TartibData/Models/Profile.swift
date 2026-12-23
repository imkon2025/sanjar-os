import Foundation
import GRDB

/// The owner of the app. There is exactly one, with a fixed id.
public struct Profile: Item {
    public static let databaseTableName = "profile"
    public static let ownerId = "me"
    public var id = Profile.ownerId, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var name = "", job = "", about = "", phone = "", telegram = "", instagram = "", email = ""
    /// A small JPEG, kept inside the encrypted database.
    public var photo: Data?
    public init() {}

    /// Contact card for the QR code. The photo is left out: it would not fit.
    public var vCard: String {
        func clean(_ value: String) -> String {
            value.replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: ";", with: "\\;")
                .replacingOccurrences(of: ",", with: "\\,")
                .replacingOccurrences(of: "\r", with: "")
                .replacingOccurrences(of: "\n", with: "\\n")
        }
        func handle(_ value: String) -> String { clean(value.replacingOccurrences(of: "@", with: "")) }
        var lines = ["BEGIN:VCARD", "VERSION:3.0", "FN:" + clean(name), "N:;" + clean(name) + ";;;"]
        if !job.isEmpty { lines.append("TITLE:" + clean(job)) }
        if !phone.isEmpty { lines.append("TEL;TYPE=CELL:" + clean(phone)) }
        if !email.isEmpty { lines.append("EMAIL:" + clean(email)) }
        if !telegram.isEmpty { lines.append("URL:https://t.me/" + handle(telegram)) }
        if !instagram.isEmpty { lines.append("URL:https://instagram.com/" + handle(instagram)) }
        lines.append("END:VCARD")
        return lines.joined(separator: "\r\n")
    }
}
