import CommonCrypto
import CryptoKit
import Foundation

/// A password protected backup file: "SJBK1", salt, iteration count, AES-GCM sealed JSON.
public enum BackupArchive {
    public static let schemaVersion = 2
    public static let minimumPasswordLength = 8
    static let magic = Data("SJBK1".utf8)

    public struct Payload: Codable, Sendable {
        public var schemaVersion = BackupArchive.schemaVersion
        public var createdAt = Date()
        public var data: Dataset
        public var files: [String: Data]
        public init(data: Dataset, files: [String: Data]) {
            self.data = data
            self.files = files
        }
    }

    public enum Failure: Error, Equatable {
        case shortPassword, notABackup, wrongPasswordOrDamaged, newerVersion, missingFile
    }

    public static func seal(_ payload: Payload, password: String, iterations: UInt32 = 600_000) throws -> Data {
        guard password.count >= minimumPasswordLength else { throw Failure.shortPassword }
        var salt = Data(count: 16)
        salt.withUnsafeMutableBytes { _ = SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        var header = magic + salt
        withUnsafeBytes(of: iterations.bigEndian) { header.append(contentsOf: $0) }
        let key = derive(password: password, salt: salt, iterations: iterations)
        let box = try AES.GCM.seal(JSONEncoder().encode(payload), using: key, authenticating: header)
        return header + box.combined!
    }

    /// Decrypts and validates without touching any stored data.
    public static func open(_ archive: Data, password: String) throws -> Payload {
        let bytes = Data(archive)
        let headerLength = magic.count + 16 + 4
        guard bytes.count > headerLength, bytes.prefix(magic.count) == magic else { throw Failure.notABackup }
        let salt = bytes.subdata(in: magic.count..<magic.count + 16)
        let iterations = bytes.subdata(in: magic.count + 16..<headerLength).reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        guard iterations > 0, iterations <= 5_000_000 else { throw Failure.notABackup }
        let key = derive(password: password, salt: salt, iterations: iterations)
        let plain: Data
        do {
            let box = try AES.GCM.SealedBox(combined: bytes.subdata(in: headerLength..<bytes.count))
            plain = try AES.GCM.open(box, using: key, authenticating: bytes.prefix(headerLength))
        } catch {
            throw Failure.wrongPasswordOrDamaged
        }
        let payload = try JSONDecoder().decode(Payload.self, from: plain)
        guard payload.schemaVersion <= schemaVersion else { throw Failure.newerVersion }
        guard payload.data.attachments.allSatisfy({ payload.files[$0.id] != nil }) else { throw Failure.missingFile }
        return payload
    }

    private static func derive(password: String, salt: Data, iterations: UInt32) -> SymmetricKey {
        var out = [UInt8](repeating: 0, count: 32)
        let saltBytes = [UInt8](salt)
        let status = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2), password, password.utf8.count, saltBytes, saltBytes.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), iterations, &out, out.count)
        precondition(status == kCCSuccess)
        return SymmetricKey(data: out)
    }
}
