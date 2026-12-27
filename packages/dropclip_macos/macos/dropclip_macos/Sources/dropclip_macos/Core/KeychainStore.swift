import Foundation
import Security

public enum KeychainStoreError: Error, Equatable {
    case unexpectedStatus(OSStatus)
}

/// Native macOS Keychain storage via `Security.framework` (PROTO-DC-V2.0 §4.2,
/// NFR-S02). Eliminates `/usr/bin/security -w <secret>` subprocesses so secret
/// bytes never appear in `argv` / `ps` output, while preserving base64 UTF-8
/// compatibility with items created by older DropClip releases.
public struct KeychainStore {
    public let account: String

    public init(account: String = "dropclip") {
        self.account = account
    }

    private func baseQuery(service: String) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrAccount: account,
            kSecAttrService: service,
        ]
    }

    public func read(service: String) throws -> Data? {
        var query = baseQuery(service: service)
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess, let raw = item as? Data else {
            throw KeychainStoreError.unexpectedStatus(status)
        }
        if let str = String(data: raw, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !str.isEmpty,
            let decoded = Data(base64Encoded: str)
        {
            return decoded
        }
        return raw
    }

    public func write(service: String, value: Data) throws {
        let encoded = Data(value.base64EncodedString().utf8)
        let query = baseQuery(service: service)
        let updateStatus = SecItemUpdate(
            query as CFDictionary,
            [kSecValueData: encoded] as CFDictionary
        )
        if updateStatus == errSecSuccess {
            return
        }
        guard updateStatus == errSecItemNotFound else {
            throw KeychainStoreError.unexpectedStatus(updateStatus)
        }
        var addQuery = query
        addQuery[kSecValueData] = encoded
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw KeychainStoreError.unexpectedStatus(addStatus)
        }
    }

    public func delete(service: String) throws {
        let status = SecItemDelete(baseQuery(service: service) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainStoreError.unexpectedStatus(status)
        }
    }
}
