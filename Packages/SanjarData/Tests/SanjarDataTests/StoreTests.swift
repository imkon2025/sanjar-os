import Foundation
import XCTest
@testable import SanjarData

final class StoreTests: XCTestCase {
    private var directory: URL!
    private let key = Data(repeating: 3, count: 32)
    private var url: URL { directory.appendingPathComponent(EncryptedDatabase.fileName) }

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }

    /// One row of every type, so a missing column in the schema fails here.
    private func fill(_ store: Store) throws {
        var client = Client(); client.name = "Клиент"; client.since = Date()
        var project = Project(); project.name = "Лоиҳа"; project.clientId = client.id; project.budget = 500_00
        var stage = Stage(); stage.projectId = project.id; stage.title = "Этап"; stage.done = true
        var task = TaskItem(); task.title = "Вазифа"; task.projectId = project.id; task.deadline = Date()
        var note = Interaction(); note.clientId = client.id; note.text = "Звонок"
        var content = Content(); content.title = "Reel"; content.publishDate = Date()
        var idea = Idea(); idea.title = "Идея"
        var money = Money(); money.amount = 10_50; money.projectId = project.id
        var event = Event(); event.title = "Встреча"
        var file = Attachment(); file.ownerId = project.id; file.name = "a.txt"
        try store.save(client); try store.save(project); try store.save(stage); try store.save(task)
        try store.save(note); try store.save(content); try store.save(idea); try store.save(money)
        try store.save(event); try store.save(file)
    }

    func testEveryTypeSurvivesReopening() throws {
        var store = try Store(url: url, key: key)
        try fill(store)
        try store.close()
        store = try Store(url: url, key: key)
        let data = try store.load()
        XCTAssertEqual(data.count, 10)
        XCTAssertEqual(data.projects.first?.budget, 500_00)
        XCTAssertEqual(data.stages.first?.done, true)
        XCTAssertEqual(data.tasks.first?.title, "Вазифа")
    }

    func testTrashRestorePurge() throws {
        let store = try Store(url: url, key: key)
        try fill(store)
        let project = try store.load().projects[0]
        try store.trash(project)
        XCTAssertTrue(try store.load().live.projects.isEmpty)
        try store.restore(try store.load().projects[0])
        XCTAssertEqual(try store.load().live.projects.count, 1)
        let files = try store.purge(project)
        let data = try store.load()
        XCTAssertEqual(files.count, 1)
        XCTAssertTrue(data.projects.isEmpty && data.stages.isEmpty && data.attachments.isEmpty)
        XCTAssertNil(data.tasks[0].projectId)
        XCTAssertNil(data.money[0].projectId)
    }

    func testBackupRoundTripAndValidation() throws {
        let store = try Store(url: url, key: key)
        try fill(store)
        let data = try store.load()
        let payload = BackupArchive.Payload(data: data, files: [data.attachments[0].id: Data("file".utf8)])
        let archive = try BackupArchive.seal(payload, password: "correct horse", iterations: 1000)

        XCTAssertThrowsError(try BackupArchive.open(archive, password: "wrong password")) {
            XCTAssertEqual($0 as? BackupArchive.Failure, .wrongPasswordOrDamaged)
        }
        var damaged = archive
        damaged[damaged.count - 1] ^= 1
        XCTAssertThrowsError(try BackupArchive.open(damaged, password: "correct horse"))
        XCTAssertThrowsError(try BackupArchive.open(Data("hello".utf8), password: "correct horse")) {
            XCTAssertEqual($0 as? BackupArchive.Failure, .notABackup)
        }
        XCTAssertThrowsError(try BackupArchive.seal(payload, password: "short"))

        try store.replaceAll(with: Dataset())
        XCTAssertEqual(try store.load().count, 0)
        let restored = try BackupArchive.open(archive, password: "correct horse")
        try store.replaceAll(with: restored.data)
        XCTAssertEqual(try store.load().count, 10)
        XCTAssertEqual(restored.files.values.first, Data("file".utf8))
    }

    func testFailedReplaceKeepsExistingData() throws {
        let store = try Store(url: url, key: key)
        try fill(store)
        var broken = Dataset()
        broken.ideas = [Idea()]
        broken.ideas.append(broken.ideas[0]) // duplicate primary key
        XCTAssertThrowsError(try store.replaceAll(with: broken))
        XCTAssertEqual(try store.load().count, 10)
    }

    func testVaultEncryptsFiles() throws {
        let vault = try Vault(directory: directory.appendingPathComponent("files"), databaseKey: key)
        try vault.write(Data("secret".utf8), id: "x")
        let raw = try Data(contentsOf: directory.appendingPathComponent("files/x"))
        XCTAssertNil(raw.range(of: Data("secret".utf8)))
        XCTAssertEqual(try vault.read("x"), Data("secret".utf8))

        var kept = Attachment(), gone = Attachment()
        kept.id = "x"
        gone.id = "purged"
        var data = Dataset()
        data.attachments = [kept, gone]
        XCTAssertEqual(vault.withoutMissingFiles(data).attachments.map(\.id), ["x"])
    }
}
