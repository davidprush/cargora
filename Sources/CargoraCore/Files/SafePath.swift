// Which relative paths a parcel may hold. A path that could leave the chosen folder is refused.
import Foundation

public enum SafePath {
    /// Control characters, and the ones that make a name read in another order than it is.
    static func isHidden(_ u: Unicode.Scalar) -> Bool { u.properties.generalCategory == .control || (0x202A...0x202E).contains(u.value) || (0x2066...0x2069).contains(u.value) || (0x2028...0x2029).contains(u.value) }

    /// Why a path cannot be used, or nil when it is fine.
    public static func problem(_ p: String) -> String? {
        if p.isEmpty { return "it is empty" }
        if p.hasPrefix("/") { return "it starts at the top of the disk" }
        if p.utf8.count > 900 { return "it is too long" }
        if p.unicodeScalars.contains(where: isHidden) { return "it holds characters that cannot be seen" }
        for c in p.split(separator: "/", omittingEmptySubsequences: false) {
            if c.isEmpty { return "it holds an empty folder name" }
            if c == "." || c == ".." { return "it points outside its own folder" }
            if c.utf8.count > 255 { return "a name in it is too long" }
        }
        return nil
    }
    /// Two paths with the same key are the same file on a Mac, where case and accent form do not matter.
    static func key(_ p: String) -> String {
        // Upper and then lower case also joins old letter forms such as ſ and s. Some disks skip invisible characters, so they are dropped too.
        let s = p.decomposedStringWithCanonicalMapping.uppercased().lowercased().decomposedStringWithCanonicalMapping
        return String(String.UnicodeScalarView(s.unicodeScalars.filter { !$0.properties.isDefaultIgnorableCodePoint }))
    }
    /// The folders above a path, outermost first.
    static func parents(_ p: String) -> [String] {
        let c = p.split(separator: "/"); return c.count < 2 ? [] : (1..<c.count).map { c.prefix($0).joined(separator: "/") }
    }
}
