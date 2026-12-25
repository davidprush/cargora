// The list inside every parcel: what it holds, and the SHA-256 of each file.
//
// A parcel is a folder named Something.cargora with manifest.json and a Files folder beside it.
import Foundation

public struct Manifest: Codable, Equatable, Sendable {
    public struct File: Codable, Equatable, Sendable {
        public let path: String, size: Int64, sha256: String, executable: Bool, modified: Date
    }
    public static let kind = "cargora.parcel", mostFiles = 20_000, fileName = "manifest.json", payload = "Files", ending = "cargora"
    static let mostBytes: Int64 = 32_000_000
    public let format: String, version: Int, id: UUID, name: String, note: String, from: String, to: String, created: Date, files: [File]

    init(name: String, note: String, from: String, to: String, created: Date, files: [File]) {
        format = Self.kind; version = 1; id = UUID(); self.name = name; self.note = note; self.from = from; self.to = to
        self.created = Date(timeIntervalSince1970: created.timeIntervalSince1970.rounded(.down)); self.files = files
    }
    public var bytes: Int64 { files.reduce(0) { $0 + $1.size } }

    func encoded() throws -> Data { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]; return try e.encode(self) }
    /// Reads a manifest from another Mac. Nothing in it is trusted until every rule here holds.
    static func read(_ d: Data) throws -> Manifest {
        let c = JSONDecoder(); c.dateDecodingStrategy = .iso8601
        guard let m = try? c.decode(Manifest.self, from: d), m.format == kind else { throw Refusal("The parcel's manifest cannot be read, so nothing in it can be checked.") }
        guard m.version == 1 else { throw Refusal("This parcel was made by a newer version of Cargora.") }
        try m.check(); return m
    }
    func check() throws {
        func bad(_ s: String) -> Refusal { Refusal("This parcel is refused. " + s) }
        guard !files.isEmpty else { throw bad("Its manifest lists no files.") }
        guard files.count <= Self.mostFiles else { throw bad("Its manifest lists more than \(Self.mostFiles) files.") }
        guard name == Text.line(name, 100), !name.isEmpty, from == Text.line(from, 40), to == Text.line(to, 40), note.count <= 2000 else { throw bad("Its name, note or labels are not usable.") }
        var seen = Set<String>()
        for f in files {
            let shown = "“\(Text.line(f.path, 80))”"
            if let p = SafePath.problem(f.path) { throw bad("The path \(shown) cannot be used, because \(p).") }
            if KeyNames.isPrivate(path: f.path) { throw bad("The path \(shown) leads into a folder for private keys.") }
            guard seen.insert(SafePath.key(f.path)).inserted else { throw bad("The path \(shown) is listed twice.") }
            guard f.sha256.utf8.count == 64, f.sha256.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else { throw bad("\(shown) has no usable SHA-256.") }
            guard f.size >= 0, f.size < 1 << 45 else { throw bad("\(shown) has an impossible size.") }
        }
        for f in files { for p in SafePath.parents(f.path) where seen.contains(SafePath.key(p)) { throw bad("“\(Text.line(p, 80))” is listed as both a file and a folder.") } }
    }
}
