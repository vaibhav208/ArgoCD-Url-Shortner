import Foundation
import CryptoKit
import Security

// Keep the encryption key in the macOS login Keychain. Only ciphertext goes on disk.
let query: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "shortener-gitops-lab",
    kSecAttrAccount as String: "backup-v1"
]
let mode = CommandLine.arguments.last!
var item: CFTypeRef?
var lookup = query
lookup[kSecReturnData as String] = true
let result = SecItemCopyMatching(lookup as CFDictionary, &item)
if result == errSecItemNotFound && mode == "encrypt" {
    var attributes = query
    attributes[kSecValueData as String] = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
    guard SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess else { exit(2) }
    guard SecItemCopyMatching(lookup as CFDictionary, &item) == errSecSuccess else { exit(3) }
}
guard let raw = item as? Data, raw.count == 32 else {
    FileHandle.standardError.write(Data("Backup key unavailable in Keychain\n".utf8))
    exit(4)
}
let key = SymmetricKey(data: raw)
let data = FileHandle.standardInput.readDataToEndOfFile()
switch mode {
case "encrypt":
    let box = try AES.GCM.seal(data, using: key)
    FileHandle.standardOutput.write(box.combined!)
case "decrypt":
    guard isatty(STDOUT_FILENO) == 0 else { exit(5) }
    let box = try AES.GCM.SealedBox(combined: data)
    FileHandle.standardOutput.write(try AES.GCM.open(box, using: key))
default: exit(1)
}
