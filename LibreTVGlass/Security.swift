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

/// 备份加密：AES-GCM，密钥由密码经 PBKDF2-HMAC-SHA256
/// （随机盐 + 高迭代次数，抗离线爆破）派生。
/// 导入兼容旧版 HKDF 加密备份（信封无 kdf 字段）与明文备份
/// （明文由上层直接解析，不走这里）。
enum BackupCrypto {
    private static let pbkdf2Iterations = 210_000

    private struct Envelope: Codable {
        var encrypted: Bool = true
        var kdf: String? = nil        // "pbkdf2-sha256"；旧备份无此字段 = HKDF
        var iterations: Int? = nil
        var salt: String
        var payload: String   // AES.GCM.SealedBox combined, base64
    }

    /// 旧版 HKDF 派生，仅用于解密旧备份
    private static func legacyKey(password: String, salt: Data) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: Data(password.utf8)),
                               salt: salt, info: Data("LibreTVGlass-backup".utf8),
                               outputByteCount: 32)
    }

    private static func pbkdf2Key(password: String, salt: Data,
                                  iterations: Int) -> SymmetricKey? {
        var derived = Data(count: 32)
        let passwordCString = password.cString(using: .utf8) ?? []
        let status: Int32 = derived.withUnsafeMutableBytes { derivedPtr in
            salt.withUnsafeBytes { saltPtr in
                passwordCString.withUnsafeBufferPointer { passwordPtr in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        passwordPtr.baseAddress,
                        max(passwordCString.count - 1, 0),
                        saltPtr.bindMemory(to: UInt8.self).baseAddress,
                        salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                        UInt32(iterations),
                        derivedPtr.bindMemory(to: UInt8.self).baseAddress,
                        32)
                }
            }
        }
        guard status == kCCSuccess else { return nil }
        return SymmetricKey(data: derived)
    }

    static func encrypt(_ data: Data, password: String) -> Data? {
        var salt = Data(count: 32)
        _ = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 32, $0.baseAddress!) }
        guard let key = pbkdf2Key(password: password, salt: salt,
                                  iterations: pbkdf2Iterations),
              let sealed = try? AES.GCM.seal(data, using: key),
              let combined = sealed.combined else { return nil }
        let env = Envelope(kdf: "pbkdf2-sha256",
                           iterations: pbkdf2Iterations,
                           salt: salt.base64EncodedString(),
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
        let key: SymmetricKey?
        if env.kdf == "pbkdf2-sha256" {
            // 迭代次数钳制，避免恶意文件用天文数字卡死导入
            let iterations = min(max(env.iterations ?? pbkdf2Iterations, 1), 2_000_000)
            key = pbkdf2Key(password: password, salt: salt, iterations: iterations)
        } else {
            key = legacyKey(password: password, salt: salt)
        }
        guard let key else { return nil }
        return try? AES.GCM.open(box, using: key)
    }
}
