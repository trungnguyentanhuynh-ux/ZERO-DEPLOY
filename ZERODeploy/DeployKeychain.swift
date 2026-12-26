import Foundation
import Security

enum DeployKeychain {
    private static let service = "com.zero.deploy.github"
    private static let accountsKey = "gh_accounts_v1"
    private static let activeAccountKey = "gh_active_account_id_v1"
    private static let renderApiKeyAccount = "render_api_key_v1"
    private static let neonApiKeyAccount = "neon_api_key_v1"
    private static let envTrashKey = "render_env_trash_v1"

    static func loadAccounts() -> [GitHubAccount] {
        guard let data = readData(account: accountsKey),
              let decoded = try? JSONDecoder().decode([GitHubAccount].self, from: data) else {
            return []
        }
        return decoded
    }

    static func saveAccounts(_ accounts: [GitHubAccount]) {
        guard let data = try? JSONEncoder().encode(accounts) else { return }
        saveData(data, account: accountsKey)
    }

    static func loadActiveAccountId() -> String? {
        guard let data = readData(account: activeAccountKey) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func saveActiveAccountId(_ id: String?) {
        guard let id = id, let data = id.data(using: .utf8) else {
            delete(account: activeAccountKey)
            return
        }
        saveData(data, account: activeAccountKey)
    }

    // MARK: - Render API Key

    static func loadRenderApiKey() -> String? {
        guard let data = readData(account: renderApiKeyAccount),
              let key = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              key.count >= 12 else {
            return nil
        }
        return key
    }

    static func saveRenderApiKey(_ key: String) {
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let data = clean.data(using: .utf8) else { return }
        saveData(data, account: renderApiKeyAccount)
    }

    static func clearRenderApiKey() {
        delete(account: renderApiKeyAccount)
    }

    // MARK: - Neon API Key

    static func loadNeonApiKey() -> String? {
        guard let data = readData(account: neonApiKeyAccount),
              let key = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              key.count >= 12 else {
            return nil
        }
        return key
    }

    static func saveNeonApiKey(_ key: String) {
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let data = clean.data(using: .utf8) else { return }
        saveData(data, account: neonApiKeyAccount)
    }

    static func clearNeonApiKey() {
        delete(account: neonApiKeyAccount)
    }

    // MARK: - Render Env Var Trash / Backup

    static func loadEnvTrash() -> [EnvVarBackupRecord] {
        guard let data = readData(account: envTrashKey),
              let decoded = try? JSONDecoder().decode([EnvVarBackupRecord].self, from: data) else {
            return []
        }
        return decoded
    }

    static func saveEnvTrash(_ items: [EnvVarBackupRecord]) {
        let capped = Array(items.prefix(30))
        guard let data = try? JSONEncoder().encode(capped) else { return }
        saveData(data, account: envTrashKey)
    }

    static func clearEnvTrash() {
        delete(account: envTrashKey)
    }

    // MARK: - Keychain primitives

    private static func readData(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
    }

    private static func saveData(_ data: Data, account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)

        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(addQuery as CFDictionary, nil)
    }

    private static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
