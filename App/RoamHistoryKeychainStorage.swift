import Foundation
import Security

/// Device-only protected storage. No Flutter-key import, cloud sync, plaintext file or token storage.
/// The open walk is saved at every step, also with the phone locked, so its item is `AfterFirstUnlock`; the finished
/// history stays `WhenUnlocked`. An open walk saved by an earlier build is read as it is and changes class on its next save.
@MainActor final class RoamHistoryKeychainStorage: RoamHistoryDataStoring {
    private let service = (Bundle.main.bundleIdentifier ?? "Questify") + ".roam-history"
    private func query(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
         kSecAttrAccount as String: key, kSecAttrSynchronizable as String: false]
    }
    private func isOpenWalk(_ key: String) -> Bool { key.hasPrefix(RoamLiveJournal.keyPrefix) }
    func read(key: String) throws -> Data? {
        var request = query(key)
        request[kSecReturnAttributes as String] = true
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        // A failed read (phone locked, Keychain busy) says nothing about the item: keep it, the walk may be unfinished.
        guard status == errSecSuccess else { throw RoamExperienceFailure.historyUnreadable }
        guard let item = result as? [String: Any],
              let data = item[kSecValueData as String] as? Data,
              KeychainItemProtection.isDeviceOnlyUnlocked(item)
                || (isOpenWalk(key) && KeychainItemProtection.isDeviceOnlyAfterFirstUnlock(item)) else {
            SecItemDelete(query(key) as CFDictionary)
            throw RoamExperienceFailure.historyUnreadable
        }
        return data
    }
    func write(_ data: Data, key: String) throws {
        let values: [String: Any] = [kSecValueData as String: data,
            kSecAttrAccessible as String: isOpenWalk(key) ? kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly : kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let status = SecItemUpdate(query(key) as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            var insertion = query(key); insertion.merge(values) { _, new in new }
            guard SecItemAdd(insertion as CFDictionary, nil) == errSecSuccess else { throw RoamExperienceFailure.historyWriteFailed }
        } else if status != errSecSuccess { throw RoamExperienceFailure.historyWriteFailed }
    }
}
