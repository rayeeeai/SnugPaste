import CryptoKit
import Foundation
import Security

protocol ClipStorage: Sendable {
    func load() throws -> WorkspaceData
    func save(_ data: WorkspaceData) throws
    func payload(_ id: UUID) throws -> ClipboardPayload
    func savePayload(_ payload: ClipboardPayload, id: UUID) throws
    func removePayload(_ id: UUID)
}

final class Vault: ClipStorage {
    private let folder: URL
    private let manifest: URL
    private let key: SymmetricKey

    convenience init() throws {
        let appSupport = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                     appropriateFor: nil, create: true)
        let root = appSupport.appendingPathComponent("StackPaste", isDirectory: true)
        let exists = FileManager.default.fileExists(atPath: root.appendingPathComponent("Library.vault").path)
        try self.init(root: root, key: Self.loadKey(create: !exists))
    }

    init(root: URL, key: SymmetricKey) throws {
        folder = root.appendingPathComponent("Clips", isDirectory: true)
        manifest = root.appendingPathComponent("Library.vault")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        self.key = key
    }

    func load() throws -> WorkspaceData {
        guard FileManager.default.fileExists(atPath: manifest.path) else { return WorkspaceData() }
        return try read(WorkspaceData.self, at: manifest)
    }

    func save(_ data: WorkspaceData) throws { try write(data, at: manifest) }
    func payload(_ id: UUID) throws -> ClipboardPayload { try read(ClipboardPayload.self, at: location(id)) }
    func savePayload(_ payload: ClipboardPayload, id: UUID) throws { try write(payload, at: location(id)) }
    func removePayload(_ id: UUID) { try? FileManager.default.removeItem(at: location(id)) }

    private func location(_ id: UUID) -> URL { folder.appendingPathComponent(id.uuidString + ".vault") }

    private func read<T: Decodable>(_ type: T.Type, at url: URL) throws -> T {
        let box = try AES.GCM.SealedBox(combined: Data(contentsOf: url))
        return try PropertyListDecoder().decode(type, from: AES.GCM.open(box, using: key))
    }

    private func write<T: Encodable>(_ value: T, at url: URL) throws {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let box = try AES.GCM.seal(encoder.encode(value), using: key)
        guard let encrypted = box.combined else { throw CocoaError(.fileWriteUnknown) }
        try encrypted.write(to: url, options: .atomic)
    }

    private static func loadKey(create: Bool) throws -> SymmetricKey {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.stackpaste.mac.vault",
            kSecAttrAccount as String: "library-key"
        ]
        var lookup = query
        lookup[kSecReturnData as String] = true
        lookup[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(lookup as CFDictionary, &result)
        if status == errSecSuccess, let existing = result as? Data, existing.count == 32 {
            return SymmetricKey(data: existing)
        }
        guard status == errSecItemNotFound, create else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status == errSecSuccess ? errSecDecode : status))
        }
        let key = SymmetricKey(size: .bits256)
        var item = query
        item[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
        let added = SecItemAdd(item as CFDictionary, nil)
        if added == errSecDuplicateItem { return try loadKey(create: false) }
        guard added == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(added)) }
        return key
    }
}

final class MemoryStorage: ClipStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var data = WorkspaceData()
    private var payloads: [UUID: ClipboardPayload] = [:]

    func load() throws -> WorkspaceData { lock.withLock { data } }
    func save(_ data: WorkspaceData) throws { lock.withLock { self.data = data } }
    func payload(_ id: UUID) throws -> ClipboardPayload {
        try lock.withLock {
            guard let payload = payloads[id] else { throw CocoaError(.fileNoSuchFile) }
            return payload
        }
    }
    func savePayload(_ payload: ClipboardPayload, id: UUID) throws { lock.withLock { payloads[id] = payload } }
    func removePayload(_ id: UUID) { _ = lock.withLock { payloads.removeValue(forKey: id) } }
}
