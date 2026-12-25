// Lists what a parcel would hold, from the files and folders that were chosen, and what is left out and why.
import Foundation

public struct Gathered: Equatable, Sendable {
    public struct Item: Equatable, Sendable, Identifiable { public let path: String, source: URL, size: Int64; public var id: String { path } }
    /// `optional` items can still be put in, one at a time, by the person packing.
    public struct Skip: Equatable, Sendable, Identifiable { public let path: String, source: URL, reason: String, optional: Bool; public var id: String { path } }
    public var items: [Item] = [], skipped: [Skip] = [], tooMany = false
    public init() {}
    public var bytes: Int64 { items.reduce(0) { $0 + $1.size } }

    /// `include` holds the source paths of key-like files that were allowed by hand, `leave` the ones taken out by hand.
    public static func scan(_ picks: [URL], include: Set<String> = [], leave: Set<String> = []) -> Gathered {
        var g = Gathered(), used = Set<String>()
        for u in picks {
            let name = u.lastPathComponent
            guard let d = try? Dir(u.deletingLastPathComponent()), let i = try? d.info(name) else { g.skipped.append(Skip(path: name, source: u, reason: "it can no longer be read", optional: false)); continue }
            if KeyNames.isPrivate(path: u.resolvingSymlinksInPath().path) { g.skipped.append(Skip(path: name, source: u, reason: "inside a folder for private keys, not opened", optional: false)); continue }
            var root = name, n = 2; let e = (name as NSString).pathExtension, b = (name as NSString).deletingPathExtension
            while used.contains(SafePath.key(root)) { root = i.kind == .folder || e.isEmpty ? "\(name) \(n)" : "\(b) \(n).\(e)"; n += 1 }
            used.insert(SafePath.key(root)); g.add(d, name, i, path: root, source: u, include, leave, depth: 0)
        }
        return g
    }
    private mutating func add(_ d: Dir, _ name: String, _ i: Info, path: String, source: URL, _ include: Set<String>, _ leave: Set<String>, depth: Int) {
        func skip(_ why: String, _ optional: Bool = false) { skipped.append(Skip(path: path, source: source, reason: why, optional: optional)) }
        if tooMany || leave.contains(source.path) { return }
        if name.hasPrefix("._"), (try? d.info(String(name.dropFirst(2)))) != nil { return }   // some disks keep a file's Finder details in a second file beside it
        if name == ".DS_Store" || name.hasPrefix("._") { return skip("a Finder file") }
        if name.hasPrefix(".cargora-") { return skip("a leftover working file") }
        if SafePath.problem(path) != nil { return skip("its name or path cannot be used") }
        switch i.kind {
        case .link: skip("a link, not a file")
        case .other: skip("not a plain file")
        case .folder:
            if KeyNames.isPrivate(path: name) { return skip("a folder for private keys, not opened") }
            if i.elsewhere { return skip("not downloaded to this Mac") }
            guard depth < 60, let s = try? d.sub(name), let names = try? s.names() else { return skip("it could not be opened") }
            for n in names {
                let u = source.appendingPathComponent(n)
                guard let c = try? s.info(n) else { skipped.append(Skip(path: path + "/" + n, source: u, reason: "it could not be read", optional: false)); continue }
                add(s, n, c, path: path + "/" + n, source: u, include, leave, depth: depth + 1)
            }
        case .file:
            if i.elsewhere { return skip("not downloaded to this Mac") }
            guard let f = try? d.file(name) else { return skip("it could not be read") }
            if !include.contains(source.path), let why = KeyNames.reason(name, start: f.start(80)) { return skip(why, true) }
            if items.count == Manifest.mostFiles { tooMany = true; return }
            items.append(Item(path: path, source: source, size: i.size))
        }
    }
}
