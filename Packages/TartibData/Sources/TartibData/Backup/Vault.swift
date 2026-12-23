import CryptoKit
import Foundation

/// Attachment files, encrypted with a key derived from the database key.
public struct Vault {
    private let directory: URL
    private let key: SymmetricKey

    public init(directory: URL, databaseKey: Data) throws {
        self.directory = directory
        key = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: databaseKey), info: Data("attachments".utf8), outputByteCount: 32)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    private func url(_ id: String) -> URL { directory.appendingPathComponent(id) }

    public func seal(_ data: Data) throws -> Data { try AES.GCM.seal(data, using: key).combined! }
    public func open(_ data: Data) throws -> Data { try AES.GCM.open(AES.GCM.SealedBox(combined: data), using: key) }

    public func write(_ data: Data, id: String) throws {
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
        options.insert(.completeFileProtection)
        #endif
        try seal(data).write(to: url(id), options: options)
    }

    public func read(_ id: String) throws -> Data { try open(Data(contentsOf: url(id))) }

    public func contains(_ id: String) -> Bool { FileManager.default.fileExists(atPath: url(id).path) }

    /// Drops attachment rows whose file no longer exists (purged after a snapshot was taken).
    public func withoutMissingFiles(_ data: Dataset) -> Dataset {
        var result = data
        result.attachments = data.attachments.filter { contains($0.id) }
        return result
    }

    public func delete(_ id: String) { try? FileManager.default.removeItem(at: url(id)) }
}
