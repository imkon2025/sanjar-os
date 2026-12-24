import Foundation
import TartibData
import SwiftUI

/// Single source of truth for the screens. Every write goes to the database, then reloads.
@MainActor
final class AppModel: ObservableObject {
    enum Phase: Equatable { case loading, ready, failed(String) }

    @Published private(set) var phase = Phase.loading
    /// Everything, including the trash.
    @Published private(set) var all = Dataset()
    /// Without the trash. This is what screens show.
    @Published private(set) var data = Dataset()
    @Published var errorMessage: String?

    private var store: Store?
    private var vault: Vault?
    private let root: URL
    private let previewDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("preview")

    private var databaseURL: URL { root.appendingPathComponent(EncryptedDatabase.fileName) }
    private var snapshotDirectory: URL { root.appendingPathComponent("Snapshots") }

    init() {
        var root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("SanjarOS")
        #if DEBUG
        // UI tests work in their own folder and never touch real data.
        if ProcessInfo.processInfo.arguments.contains("-uitest") {
            root = FileManager.default.temporaryDirectory.appendingPathComponent("uitest")
            if !ProcessInfo.processInfo.arguments.contains("-keep") { try? FileManager.default.removeItem(at: root) }
        }
        #endif
        self.root = root
    }

    func open() {
        guard store == nil else { return }
        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            // The key never leaves this iPhone, so an iCloud copy of the database would be unreadable.
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var folder = root
            try folder.setResourceValues(values)

            let key: Data
            if let existing = try KeyStore.load() {
                key = existing
            } else if FileManager.default.fileExists(atPath: databaseURL.path) {
                phase = .failed(L.t("Ключ базы данных не найден. Данные не изменены. Их можно восстановить из резервной копии.",
                                    "Калиди пойгоҳи додаҳо ёфт нашуд. Маълумот тағйир наёфт. Онро аз нусхаи эҳтиётӣ барқарор кардан мумкин аст."))
                return
            } else {
                key = try KeyStore.create()
            }
            store = try Store(url: databaseURL, key: key)
            vault = try Vault(directory: root.appendingPathComponent("Files"), databaseKey: key)
            try? FileManager.default.removeItem(at: previewDirectory)
            try reload()
            phase = .ready
            dailySnapshot()
        } catch {
            store = nil
            phase = .failed(L.t("Не удалось открыть базу данных. Файл не изменён.", "Пойгоҳи додаҳо кушода нашуд. Файл тағйир наёфт.") + "\n\(error)")
        }
    }

    /// Sets the unreadable database aside (never deletes it) and starts an empty one.
    func startOverKeepingOldFiles() {
        let aside = root.appendingPathComponent("Damaged-\(Int(Date().timeIntervalSince1970))")
        do {
            try FileManager.default.createDirectory(at: aside, withIntermediateDirectories: true)
            for name in try FileManager.default.contentsOfDirectory(atPath: root.path) where name.hasPrefix(EncryptedDatabase.fileName) || name == "Files" {
                try FileManager.default.moveItem(at: root.appendingPathComponent(name), to: aside.appendingPathComponent(name))
            }
            // Old snapshots must not be rotated out by the new, empty database.
            for url in snapshots where url.lastPathComponent.hasPrefix("day-") {
                try FileManager.default.moveItem(at: url, to: snapshotDirectory.appendingPathComponent("kept-" + url.lastPathComponent))
            }
            open()
        } catch { report(error) }
    }

    private func reload() throws {
        guard let store else { return }
        all = try store.load()
        data = all.live
        Notifications.reschedule(data)
    }

    private func report(_ error: Error) {
        errorMessage = L.t("Операция не выполнена. ", "Амал иҷро нашуд. ") + "\(error)"
    }

    private func write(_ body: (Store) throws -> Void) {
        guard let store else { return }
        do {
            try body(store)
            try reload()
        } catch { report(error) }
    }

    func save<T: Item>(_ item: T) { write { try $0.save(item) } }
    func trash<T: Item>(_ item: T) { write { try $0.trash(item) } }
    func restore<T: Item>(_ item: T) { write { try $0.restore(item) } }
    func purge<T: Item>(_ item: T) {
        write { store in try store.purge(item).forEach { vault?.delete($0) } }
    }

    func toggleDone(_ task: TaskItem) {
        var task = task
        task.status = task.status == .completed ? .planned : .completed
        task.completedAt = task.status == .completed ? Date() : nil
        save(task)
    }

    func clientName(_ id: String?) -> String? { data.clients.first { $0.id == id }?.name }
    func projectName(_ id: String?) -> String? { data.projects.first { $0.id == id }?.name }

    // MARK: Attachments

    static let attachmentLimit = 25_000_000

    func attach(_ content: Data, name: String, to ownerId: String) {
        guard content.count <= Self.attachmentLimit else {
            errorMessage = L.t("Файл больше 25 МБ.", "Файл аз 25 МБ калонтар аст.")
            return
        }
        var file = Attachment()
        file.ownerId = ownerId
        file.name = name
        file.size = content.count
        write { store in
            try vault?.write(content, id: file.id)
            try store.save(file)
        }
    }

    /// A temporary clear copy for preview or playback. Removed on lock and on launch.
    func openAttachment(_ file: Attachment) -> URL? {
        do {
            guard let content = try vault?.read(file.id) else { return nil }
            let directory = previewDirectory.appendingPathComponent(file.id)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent(file.name.replacingOccurrences(of: "/", with: "-"))
            try content.write(to: url, options: [.atomic, .completeFileProtection])
            return url
        } catch {
            report(error)
            return nil
        }
    }

    /// A clear file to hand to the share sheet. Removed with the previews.
    func temporaryFile(_ content: Data, name: String) -> URL? {
        do {
            try FileManager.default.createDirectory(at: previewDirectory, withIntermediateDirectories: true)
            let url = previewDirectory.appendingPathComponent(name.replacingOccurrences(of: "/", with: "-"))
            try content.write(to: url, options: [.atomic, .completeFileProtection])
            return url
        } catch {
            report(error)
            return nil
        }
    }

    func clearPreviews() { try? FileManager.default.removeItem(at: previewDirectory) }

    // MARK: Backup

    private func payload() throws -> BackupArchive.Payload {
        guard let store, let vault else { throw CocoaError(.fileNoSuchFile) }
        // A file that is gone cannot be backed up; a file that exists but cannot be read is an error.
        let data = vault.withoutMissingFiles(try store.load())
        var files: [String: Data] = [:]
        for file in data.attachments { files[file.id] = try vault.read(file.id) }
        return BackupArchive.Payload(data: data, files: files)
    }

    func makeBackup(password: String) async throws -> Data {
        let payload = try payload()
        return try await Task.detached { try BackupArchive.seal(payload, password: password) }.value
    }

    /// Restores a validated backup. The current state is kept as a snapshot first.
    func restoreBackup(_ payload: BackupArchive.Payload) throws {
        guard let store, let vault else { return }
        try writeSnapshot(name: "before-restore")
        for (id, content) in payload.files { try vault.write(content, id: id) }
        try store.replaceAll(with: payload.data)
        try reload()
    }

    // MARK: Local snapshots

    /// Encrypted copies on this iPhone, protecting against mistakes and a damaged database.
    var snapshots: [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: snapshotDirectory, includingPropertiesForKeys: nil)) ?? [])
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    private func writeSnapshot(name: String) throws {
        guard let store, let vault else { return }
        try FileManager.default.createDirectory(at: snapshotDirectory, withIntermediateDirectories: true)
        let content = try vault.seal(JSONEncoder().encode(store.load()))
        try content.write(to: snapshotDirectory.appendingPathComponent(name), options: [.atomic, .completeFileProtection])
    }

    private func dailySnapshot() {
        guard all.count > 0 else { return }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        do {
            try writeSnapshot(name: "day-\(formatter.string(from: Date()))")
            for old in snapshots.filter({ $0.lastPathComponent.hasPrefix("day-") }).dropFirst(3) {
                try FileManager.default.removeItem(at: old)
            }
        } catch { report(error) }
    }

    /// Restores rows from a snapshot. Attachment files that were purged since are not recreated.
    func restoreSnapshot(_ url: URL) {
        guard let vault else { return }
        write { store in
            let rows = try JSONDecoder().decode(Dataset.self, from: vault.open(Data(contentsOf: url)))
            try writeSnapshot(name: "before-restore")
            try store.replaceAll(with: vault.withoutMissingFiles(rows))
        }
    }

    func importMoney(_ rows: [Money]) { write { store in try rows.forEach { try store.save($0) } } }

    func eraseEverything() {
        write { store in
            var empty = Dataset()
            empty.profiles = []
            try store.replaceAll(with: empty)
            try? FileManager.default.removeItem(at: snapshotDirectory)
            try? FileManager.default.removeItem(at: gameDirectory)
            for file in all.attachments { vault?.delete(file.id) }
        }
    }

    /// The game keeps its saves apart from the database.
    var gameDirectory: URL { root.appendingPathComponent("Game") }

    var storageSize: Int {
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey])
        var total = 0
        while let url = files?.nextObject() as? URL {
            total += (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        }
        return total
    }
}
