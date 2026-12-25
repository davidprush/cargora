// Names that usually hold a private key, a password or an access token. These are skipped when packing.
import Foundation

public enum KeyNames {
    /// Folders that are never opened, whatever is in them.
    static let folders: Set<String> = [".ssh", ".gnupg", ".aws", ".azure", ".kube", ".password-store", "keychains"]
    static let names: Set<String> = [".netrc", "_netrc", ".npmrc", ".pypirc", ".git-credentials", ".htpasswd", ".pgpass", ".my.cnf", ".dockercfg", ".vault-token", "credentials", "credentials.json", "authorized_keys", "known_hosts", "secrets.json", "secrets.yml", "secrets.yaml", "secrets.toml"]
    static let endings: Set<String> = ["pem", "p12", "pfx", "p8", "key", "ppk", "jks", "keystore", "kdbx", "ovpn", "keychain", "keychain-db", "agekey", "env"]

    /// Why a file looks like a secret, or nil. `start` is the beginning of its contents.
    static func reason(_ name: String, start: Data) -> String? {
        let n = name.lowercased(), end = (n as NSString).pathExtension, base = (n as NSString).deletingPathExtension
        if n == ".env" || n.hasPrefix(".env.") || n.hasPrefix(".envrc") { return "often holds passwords" }
        if n.hasPrefix("id_") || n.hasPrefix("ssh_host_") || ["_rsa", "_ed25519", "_ecdsa", "_dsa"].contains(where: { base.hasSuffix($0) || base.hasSuffix(String("-" + $0.dropFirst())) }) { return "named like an SSH key" }
        if names.contains(n) { return "named like saved credentials" }
        // A Keynote presentation also ends in .key, and starts as a zip archive.
        if endings.contains(end), !(end == "key" && start.starts(with: [0x50, 0x4b, 0x03, 0x04])) { return "often a key" }
        if let s = String(data: start.prefix(80), encoding: .ascii), s.contains("-----BEGIN"), s.contains("PRIVATE KEY") { return "starts like a private key" }
        return nil
    }
    public static func isPrivate(path: String) -> Bool { path.split(separator: "/").contains { folders.contains(SafePath.key(String($0))) } }
}
