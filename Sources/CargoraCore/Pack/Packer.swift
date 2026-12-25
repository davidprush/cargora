// Writes a parcel: a copy of each file, and the manifest with a SHA-256 of exactly the bytes that were copied.
import Foundation

public struct Order: Sendable {
    public var name: String, note: String, from: String, to: String, items: [Gathered.Item]
    public init(name: String, note: String = "", from: String = "", to: String = "", items: [Gathered.Item]) { self.name = name; self.note = note; self.from = from; self.to = to; self.items = items }
}

public enum Packer {
    /// The finished parcel, already read back and checked. Nothing is ever replaced: a name in use gets a number.
    public static func pack(_ o: Order, into folder: URL, now: Date = Date(), _ meter: Meter = Meter()) throws -> Inspection {
        let fm = FileManager.default, name = Text.line(o.name, 100), size = o.items.reduce(0) { $0 + $1.size }
        guard !o.items.isEmpty else { throw Refusal("Choose at least one file to pack.") }
        guard !name.isEmpty else { throw Refusal("Give the parcel a name.") }
        guard o.note.count <= 2000 else { throw Refusal("The note is \(o.note.count) characters. At most 2000 fit.") }
        if !fm.fileExists(atPath: folder.path) { try Disk.privateFolder(folder) }
        try Disk.room(at: folder, for: size); meter.expect(size * 2)

        let work = folder.appendingPathComponent(".cargora-packing-" + UUID().uuidString.prefix(8))
        try fm.createDirectory(at: work.appendingPathComponent(Manifest.payload), withIntermediateDirectories: true)
        do {
            let root = try Dir(work), out = try root.sub(Manifest.payload); var files: [Manifest.File] = []
            for i in o.items {
                let source = try Dir(i.source.deletingLastPathComponent()).file(i.source.lastPathComponent), info = try source.info()
                for p in SafePath.parents(i.path) { let (d, leaf) = try out.walk(p); if try d.info(leaf) == nil { try d.make(leaf) } }
                let (d, leaf) = try out.walk(i.path), copy = try d.create(leaf), s = try source.sum(into: copy, meter)
                try copy.setMode(0o644); try copy.setMark(source.mark)
                files.append(.init(path: i.path, size: s.size, sha256: s.sha, executable: info.runs, modified: info.modified))
            }
            let m = Manifest(name: name, note: o.note, from: Text.line(o.from, 40), to: Text.line(o.to, 40), created: now, files: files)
            try m.check()
            let f = try root.create(Manifest.fileName); try f.write(m.encoded()); try f.setMode(0o644); try f.sync()
            guard try Inspector.inspect(work, meter).passed else { throw Refusal("The parcel did not match its own manifest after it was written, so it was thrown away. The disk may have a problem.") }

            let base = fileName(name); var end = base + "." + Manifest.ending, n = 2; let d = try Dir(folder)
            while true {
                if try d.info(end) == nil { do { try d.move(work.lastPathComponent, end); break } catch let e as DiskError where e.code == EEXIST {} }
                end = "\(base) \(n).\(Manifest.ending)"; n += 1
            }
            return try Inspector.inspect(folder.appendingPathComponent(end, isDirectory: true), content: false)
        } catch { try? fm.removeItem(at: work); throw error }
    }
    /// A parcel name as a file name.
    static func fileName(_ s: String) -> String {
        var n = s.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        while n.hasPrefix(".") { n.removeFirst() }
        while n.utf8.count > 200 { n.removeLast() }
        n = n.trimmingCharacters(in: .whitespaces); return n.isEmpty ? "Parcel" : n
    }
}
