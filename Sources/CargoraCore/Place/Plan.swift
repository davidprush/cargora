// What placing a parcel in a folder would do, worked out before anything is copied.
import Foundation

public enum Decision: String, Sendable { case replace, keep }

public struct Plan: Equatable, Sendable {
    public struct Existing: Equatable, Sendable { public let sha: String, size: Int64, modified: Date }
    public enum State: Equatable, Sendable { case new, same, differs(Existing), blocked(String) }
    public struct Row: Equatable, Sendable, Identifiable { public let file: Manifest.File, state: State; public var id: String { file.path } }
    public let inspection: Inspection, folder: URL, rows: [Row]

    public static func make(_ i: Inspection, in folder: URL, _ meter: Meter = Meter()) throws -> Plan {
        guard i.passed else { throw Refusal("This parcel has not passed verification, so nothing in it can be placed.") }
        let u = folder.resolvingSymlinksInPath()
        guard let root = try? Dir(u) else { throw Refusal("“\(folder.lastPathComponent)” cannot be opened. Choose another folder.") }
        if Disk.isInside(u, i.url) { throw Refusal("That folder is inside the parcel itself. Choose another folder.") }
        if KeyNames.isPrivate(path: u.path) { throw Refusal("Cargora does not write to folders for private keys.") }
        guard access(u.path, W_OK) == 0 else { throw Refusal("“\(folder.lastPathComponent)” cannot be written to. Choose another folder.") }
        return Plan(inspection: i, folder: u, rows: try i.manifest.files.map { Row(file: $0, state: try state($0, root, meter)) })
    }
    private static func state(_ f: Manifest.File, _ root: Dir, _ meter: Meter) throws -> State {
        for p in SafePath.parents(f.path) {
            let (d, leaf) = try root.walk(p); guard let i = try d.info(leaf) else { return .new }
            if i.kind != .folder { return .blocked(i.kind == .link ? "“\(p)” is a link there, and Cargora does not follow links." : "“\(p)” is a file there, and this parcel needs a folder.") }
        }
        let (d, leaf) = try root.walk(f.path); guard let i = try d.info(leaf) else { return .new }
        guard i.kind == .file else { return .blocked(i.kind == .folder ? "A folder has this name there." : "A link or special file has this name there.") }
        do { let s = try d.file(leaf).sum(meter); return s.sha == f.sha256 ? .same : .differs(.init(sha: s.sha, size: s.size, modified: i.modified)) }
        catch let e as DiskError { return .blocked("The file there cannot be read, so it cannot be compared. " + e.localizedDescription) }
    }
    public var blocked: Int { rows.count { if case .blocked = $0.state { true } else { false } } }
    public var new: Int { rows.count { $0.state == .new } }
    public var same: Int { rows.count { $0.state == .same } }
    public var differing: [Row] { rows.filter { if case .differs = $0.state { true } else { false } } }
    public func undecided(_ c: [String: Decision]) -> Int { differing.count { c[$0.id] == nil } }
    /// How many files would be written with these choices.
    public func writes(_ c: [String: Decision]) -> Int { new + differing.count { c[$0.id] == .replace } }
    public func isReady(_ c: [String: Decision]) -> Bool { blocked == 0 && undecided(c) == 0 && writes(c) > 0 }
}
