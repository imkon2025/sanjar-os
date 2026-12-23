import Foundation
import GRDB
import XCTest
@testable import TartibData

final class ProfileTests: XCTestCase {
    private var directory: URL!
    private let key = Data(repeating: 5, count: 32)
    private var url: URL { directory.appendingPathComponent(EncryptedDatabase.fileName) }

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }

    func testUpgradingFromTheFirstSchemaKeepsData() throws {
        let old = try EncryptedDatabase.open(at: url, key: key)
        try Schema.migrator.migrate(old, upTo: "v1")
        // Raw SQL: the current model already has columns the first schema does not.
        try old.write { db in
            try db.execute(sql: "INSERT INTO idea (id, createdAt, updatedAt, title, details, tags, link, category, priority, status) VALUES ('i', '2026-01-01 00:00:00.000', '2026-01-01 00:00:00.000', 'Old', '', '', '', 'other', 'medium', 'new')")
        }
        try old.close()

        let store = try Store(url: url, key: key)
        XCTAssertEqual(try store.load().ideas.map(\.title), ["Old"])
        var profile = Profile()
        profile.name = "Санҷарбек"
        profile.photo = Data([1, 2, 3])
        try store.save(profile)
        XCTAssertEqual(try store.load().profile?.photo, Data([1, 2, 3]))
    }

    func testDataWithoutProfilesKeepsTheCurrentOne() throws {
        let store = try Store(url: url, key: key)
        try store.save(Profile())
        // A backup made before profiles existed has no such key.
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(Dataset())) as! [String: Any]
        json["profiles"] = nil
        let old = try JSONDecoder().decode(Dataset.self, from: JSONSerialization.data(withJSONObject: json))
        try store.replaceAll(with: old)
        XCTAssertNotNil(try store.load().profile)

        var empty = Dataset()
        empty.profiles = []
        try store.replaceAll(with: empty)
        XCTAssertNil(try store.load().profile)
    }

    func testVCardEscapesSeparators() {
        var profile = Profile()
        profile.name = "A;B,C"
        profile.about = "x"
        profile.telegram = "@name"
        XCTAssertTrue(profile.vCard.contains("FN:A\\;B\\,C"))
        XCTAssertTrue(profile.vCard.contains("URL:https://t.me/name"))
        XCTAssertFalse(profile.vCard.contains("TEL"))
    }
}
