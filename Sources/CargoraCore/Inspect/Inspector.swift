// Compares every file in a parcel with its manifest. Reading is all it does.
import Foundation

public enum Verdict: String, Codable, Sendable { case pass, mismatch, missing, extra }

public struct Inspection: Equatable, Sendable {
    public struct Row: Equatable, Sendable, Identifiable {
        public let path: String, verdict: Verdict, expected: String?, found: String?, size: Int64, foundSize: Int64?, why: String
        public var id: String { (verdict == .extra ? "+" : "") + path }
    }
    /// `code` is the SHA-256 of the manifest. Two parcels with the same code list the same files.
    public let url: URL, manifest: Manifest, code: String, rows: [Row], ignored: [String]
    /// False for a parcel whose contents have not been read, only listed.
    public let checked: Bool
    public var passed: Bool { checked && rows.allSatisfy { $0.verdict == .pass } }
    public func count(_ v: Verdict) -> Int { rows.count { $0.verdict == v } }
}

public enum Inspector {
    static let mostEntries = 60_000
    /// With `content` off only the manifest is read, for lists.
    public static func inspect(_ u: URL, _ meter: Meter = Meter(), content: Bool = true) throws -> Inspection {
        let url = u.resolvingSymlinksInPath()
        guard let root = try? Dir(url) else { throw Refusal("“\(u.lastPathComponent)” is not a Cargora parcel, or it cannot be opened.") }
        let (m, code) = try manifest(root, u.lastPathComponent)
        if !content { return Inspection(url: url, manifest: m, code: code, rows: [], ignored: [], checked: false) }
        meter.expect(m.bytes)

        var there: [(path: String, info: Info)] = [], ignored: [String] = []
        try list(root, "", 0, &there, &ignored)
        let expected = Set(m.files.map { Manifest.payload + "/" + $0.path }).union([Manifest.fileName])
        var rows: [Inspection.Row] = []
        for f in m.files {
            func row(_ v: Verdict, _ why: String, _ found: String? = nil, _ size: Int64? = nil) { rows.append(.init(path: f.path, verdict: v, expected: f.sha256, found: found, size: f.size, foundSize: size, why: why)) }
            do {
                let (d, leaf) = try root.walk(Manifest.payload + "/" + f.path)
                guard let i = try d.info(leaf) else { row(.missing, "Listed in the manifest, but not in the parcel."); continue }
                guard i.kind == .file else { row(.mismatch, i.kind == .link ? "A link is in its place. Cargora does not follow it." : "Something that is not a file is in its place."); continue }
                let s = try d.file(leaf).sum(meter)
                if s.sha == f.sha256, s.size == f.size { row(.pass, "The contents match the manifest.", s.sha, s.size) } else { row(.mismatch, "The contents are not the ones that were packed.", s.sha, s.size) }
            } catch let e as CancellationError { throw e }
            catch let e as DiskError { if e.code == ENOENT { row(.missing, "Listed in the manifest, but not in the parcel.") } else { row(.mismatch, e.localizedDescription) } }
        }
        for t in there where !expected.contains(t.path) {
            let inside = t.path.hasPrefix(Manifest.payload + "/") ? String(t.path.dropFirst(Manifest.payload.count + 1)) : t.path
            rows.append(.init(path: inside, verdict: .extra, expected: nil, found: nil, size: t.info.size, foundSize: t.info.size, why: t.info.kind == .file ? "In the parcel, but not in the manifest." : "A link or special file that is not in the manifest."))
        }
        return Inspection(url: url, manifest: m, code: code, rows: rows, ignored: ignored, checked: true)
    }
    static func manifest(_ root: Dir, _ name: String) throws -> (Manifest, String) {
        guard let f = try? root.file(Manifest.fileName) else { throw Refusal("“\(name)” is not a Cargora parcel. It has no manifest.") }
        guard try f.info().size <= Manifest.mostBytes else { throw Refusal("The manifest in “\(name)” is too large to be real.") }
        let d = f.start(Int(try f.info().size)); return (try Manifest.read(d), Disk.sha(d))
    }
    private static func list(_ d: Dir, _ at: String, _ depth: Int, _ out: inout [(path: String, info: Info)], _ ignored: inout [String]) throws {
        let names = try d.names(), all = Set(names)
        for n in names {
            guard let i = try d.info(n) else { continue }
            // Finder and some disks add these by themselves. They are never placed, so they do not fail a parcel.
            if i.kind == .file, n == ".DS_Store" || (n.hasPrefix("._") && all.contains(String(n.dropFirst(2)))) { ignored.append(at + n); continue }
            if i.kind == .folder { guard depth < 80 else { throw Refusal("The parcel's folders are nested too deeply.") }; try list(d.sub(n), at + n + "/", depth + 1, &out, &ignored) } else { out.append((at + n, i)) }
            if out.count + ignored.count > mostEntries { throw Refusal("The parcel holds far more files than a parcel can list.") }
        }
    }
}
