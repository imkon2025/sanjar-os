import Foundation
import GRDB

/// Opens the encrypted TARTIB OS database. The app does not call this yet:
/// key storage, schema and migrations belong to stage 2.
public enum EncryptedDatabase {
    public static let fileName = "SANJAR_OS.sqlite"
    public static let keyLength = 32

    public enum Failure: Error, Equatable {
        case invalidKeyLength
        /// The linked SQLite is not SQLCipher, so data would be written in clear text.
        case cipherUnavailable
    }

    public static func open(at url: URL, key: Data) throws -> DatabasePool {
        guard key.count == keyLength else { throw Failure.invalidKeyLength }

        var configuration = Configuration()
        configuration.prepareDatabase { db in
            // Checked before any write, so a plain SQLite build can never create the file.
            guard try String.fetchOne(db, sql: "PRAGMA cipher_version") != nil else {
                throw Failure.cipherUnavailable
            }
            try db.usePassphrase(key)
        }
        return try DatabasePool(path: url.path, configuration: configuration)
    }
}
