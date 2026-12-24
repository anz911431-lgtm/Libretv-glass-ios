import Foundation
import UIKit
import CryptoKit
import Security

/// 钥匙串存取（代理密码等敏感信息，不进 UserDefaults/备份）
enum KeychainStore {
    private static let service = "com.example.libretvglass"
    static func set(_ value: String, key: String) {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: key]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty, let data = value.data(using: .utf8) else { return }
        var attrs = query
        attrs[kSecValueData as String] = data
        attrs[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(attrs as CFDictionary, nil)
    }
    static func get(key: String) -> String {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: key,
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
    /// 旧版明文密码迁移：UserDefaults 有则搬进钥匙串并删除明文
    static func migrateProxyPassword() {
        let defaults = UserDefaults.standard
        if let old = defaults.string(forKey: "apiProxyPassword"), !old.isEmpty {
            if get(key: "apiProxyPassword").isEmpty { set(old, key: "apiProxyPassword") }
            defaults.removeObject(forKey: "apiProxyPassword")
        }
    }
}

/// 敏感内容复制：仅本机、60 秒后自动过期清除
enum SecureClipboard {
    static func copy(_ text: String) {
        UIPasteboard.general.setItems(
            [[UIPasteboard.typeAutomatic: text]],
            options: [.localOnly: true,
                      .expirationDate: Date().addingTimeInterval(60)])
    }
}

/// 备份加密：AES-GCM，密钥由密码经 HKDF-SHA256（随机盐）派生
enum BackupCrypto {
    private struct Envelope: Codable {
        var encrypted: Bool = true
        var salt: String
        var payload: String   // AES.GCM.SealedBox combined, base64
    }
    private static func key(password: String, salt: Data) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: Data(password.utf8)),
                               salt: salt, info: Data("LibreTVGlass-backup".utf8),
                               outputByteCount: 32)
    }
    static func encrypt(_ data: Data, password: String) -> Data? {
        var salt = Data(count: 16)
        _ = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        guard let sealed = try? AES.GCM.seal(data, using: key(password: password, salt: salt)),
              let combined = sealed.combined else { return nil }
        let env = Envelope(salt: salt.base64EncodedString(),
                           payload: combined.base64EncodedString())
        return try? JSONEncoder().encode(env)
    }
    static func isEncrypted(_ data: Data) -> Bool {
        (try? JSONDecoder().decode(Envelope.self, from: data))?.encrypted == true
    }
    static func decrypt(_ data: Data, password: String) -> Data? {
        guard let env = try? JSONDecoder().decode(Envelope.self, from: data),
              let salt = Data(base64Encoded: env.salt),
              let combined = Data(base64Encoded: env.payload),
              let box = try? AES.GCM.SealedBox(combined: combined) else { return nil }
        return try? AES.GCM.open(box, using: key(password: password, salt: salt))
    }
}
