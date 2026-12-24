import Foundation

/// One save file on the phone, with the previous one kept beside it.
public struct SaveStore: Sendable {
    public let directory: URL

    public init(directory: URL) { self.directory = directory }

    private var file: URL { directory.appendingPathComponent("save.json") }
    private var backup: URL { directory.appendingPathComponent("save.bak.json") }

    public var exists: Bool {
        FileManager.default.fileExists(atPath: file.path) || FileManager.default.fileExists(atPath: backup.path)
    }

    /// The last good save. A damaged file falls back to the one before it.
    public func load() -> GameState? {
        for url in [file, backup] {
            if let data = try? Data(contentsOf: url), let state = try? JSONDecoder().decode(GameState.self, from: data) {
                return state
            }
        }
        return nil
    }

    public func save(_ state: GameState) throws {
        let manager = FileManager.default
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(state)
        if let old = try? Data(contentsOf: file), (try? JSONDecoder().decode(GameState.self, from: old)) != nil {
            try old.write(to: backup, options: .atomic)
        }
        try data.write(to: file, options: .atomic)
    }

    public func delete() {
        try? FileManager.default.removeItem(at: directory)
    }
}
