import Foundation
import UIKit
import CryptoKit
import CommonCrypto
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

/// 备份加密：AES-GCM，密钥由密码经 PBKDF2-HMAC-SHA256（随机盐、高迭代）派生。
/// 1.3.8 及更早的备份用的是 HKDF（没有迭代次数字段），仍可导入。
enum BackupCrypto {
    private static let iterations = 600_000

    private struct Envelope: Codable {
        var encrypted: Bool = true
        var salt: String
        var payload: String   // AES.GCM.SealedBox combined, base64
        var iterations: Int?  // nil = 旧版 HKDF 备份
    }

    private static func deriveKey(password: String, salt: Data, iterations: Int?) -> SymmetricKey? {
        guard let iterations else {
            return HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: Data(password.utf8)),
                                          salt: salt, info: Data("LibreTVGlass-backup".utf8),
                                          outputByteCount: 32)
        }
        // 上限防止被篡改的备份文件让 App 长时间卡死
        guard (1...5_000_000).contains(iterations) else { return nil }
        let length = 32
        var derived = [UInt8](repeating: 0, count: length)
        let status = salt.withUnsafeBytes { saltBytes in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),
                                 password, password.utf8.count,
                                 saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                 CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                                 UInt32(iterations),
                                 &derived, length)
        }
        return status == Int32(kCCSuccess) ? SymmetricKey(data: derived) : nil
    }

    static func encrypt(_ data: Data, password: String) -> Data? {
        let salt = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        guard let key = deriveKey(password: password, salt: salt, iterations: iterations),
              let combined = try? AES.GCM.seal(data, using: key).combined else { return nil }
        let envelope = Envelope(salt: salt.base64EncodedString(),
                                payload: combined.base64EncodedString(),
                                iterations: iterations)
        return try? JSONEncoder().encode(envelope)
    }

    static func isEncrypted(_ data: Data) -> Bool {
        (try? JSONDecoder().decode(Envelope.self, from: data))?.encrypted == true
    }

    static func decrypt(_ data: Data, password: String) -> Data? {
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data),
              let salt = Data(base64Encoded: envelope.salt),
              let combined = Data(base64Encoded: envelope.payload),
              let box = try? AES.GCM.SealedBox(combined: combined),
              let key = deriveKey(password: password, salt: salt, iterations: envelope.iterations)
        else { return nil }
        return try? AES.GCM.open(box, using: key)
    }
}
