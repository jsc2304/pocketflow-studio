import Foundation
import Security

public struct SpeechAPIKeyStore: Sendable {
    public static let notes = SpeechAPIKeyStore(service: "local.betterwispr.meeting-test.notes-api")
    private let readAccount: @Sendable (String) throws -> String?
    private let saveAccount: @Sendable (String, String) throws -> Void

    init(readAccount: @escaping @Sendable (String) throws -> String?,
         saveAccount: @escaping @Sendable (String, String) throws -> Void) {
        self.readAccount = readAccount
        self.saveAccount = saveAccount
    }

    public init(service: String = "local.betterwispr.meeting-test.speech-api") {
        let keychain = DeviceKeychain(service: service)
        self.init(readAccount: keychain.read, saveAccount: keychain.save)
    }

    public func read(for connection: SpeechConnection) throws -> String? {
        try readAccount(connection.keychainAccount)
    }

    public func save(_ key: String, for connection: SpeechConnection) throws {
        try saveAccount(connection.keychainAccount, key)
    }
}

private struct DeviceKeychain: Sendable {
    let service: String

    func read(account: String) throws -> String? {
        var query = query(for: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data,
              let key = String(data: data, encoding: .utf8) else { throw SpeechAPIError.keychain(status) }
        return key
    }

    func save(account: String, key: String) throws {
        let query = query(for: account)
        guard !key.isEmpty else {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw SpeechAPIError.keychain(status) }
            return
        }
        let values = [kSecValueData as String: Data(key.utf8)]
        var status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            var item = query.merging(values) { _, new in new }
            item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw SpeechAPIError.keychain(status) }
    }

    private func query(for account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account,
         kSecAttrSynchronizable as String: false]
    }
}
