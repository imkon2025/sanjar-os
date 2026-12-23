import Foundation
import GRDB
import XCTest
@testable import TartibData

final class EncryptedDatabaseTests: XCTestCase {
    private var directory: URL!
    private var url: URL { directory.appendingPathComponent(EncryptedDatabase.fileName) }
    private let key = Data(repeating: 7, count: EncryptedDatabase.keyLength)

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    private func createSample() throws {
        let pool = try EncryptedDatabase.open(at: url, key: key)
        try pool.write { db in
            try db.execute(sql: "CREATE TABLE sample(value TEXT)")
            try db.execute(sql: "INSERT INTO sample VALUES ('Тартиб ҷӣқӯҳ')")
        }
        try pool.close()
    }

    func testDataSurvivesReopeningWithTheSameKey() throws {
        try createSample()
        let pool = try EncryptedDatabase.open(at: url, key: key)
        let value = try pool.read { try String.fetchOne($0, sql: "SELECT value FROM sample") }
        XCTAssertEqual(value, "Тартиб ҷӣқӯҳ")
    }

    func testFileIsNotPlainSQLite() throws {
        try createSample()
        let header = try Data(contentsOf: url).prefix(15)
        XCTAssertNotEqual(header, Data("SQLite format 3".utf8))
    }

    func testWrongKeyCannotRead() throws {
        try createSample()
        let wrong = Data(repeating: 8, count: EncryptedDatabase.keyLength)
        XCTAssertThrowsError(try {
            let pool = try EncryptedDatabase.open(at: url, key: wrong)
            _ = try pool.read { try String.fetchOne($0, sql: "SELECT value FROM sample") }
        }())
    }

    func testShortKeyIsRejected() {
        XCTAssertThrowsError(try EncryptedDatabase.open(at: url, key: Data([1, 2, 3]))) {
            XCTAssertEqual($0 as? EncryptedDatabase.Failure, .invalidKeyLength)
        }
    }
}
