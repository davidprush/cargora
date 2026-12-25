// Copies verified files into the chosen folder, keeps a backup of every file it replaces, and can undo it.
import Foundation

public enum Placer {
    static let record = "entry.json"
    static func home(_ backups: URL, _ id: UUID) -> URL { backups.appendingPathComponent(id.uuidString, isDirectory: true) }

    /// Either every chosen file is placed, or nothing changes. Each file is checked again while it is copied.
    public static func place(_ plan: Plan, _ choices: [String: Decision], backups: URL, now: Date = Date(), _ meter: Meter = Meter()) throws -> Entry {
        let i = plan.inspection, fm = FileManager.default
        guard i.passed else { throw Refusal("This parcel has not passed verification, so nothing in it can be placed.") }
        guard plan.blocked == 0 else { throw Refusal("Something is in the way in the chosen folder.") }
        guard plan.undecided(choices) == 0 else { throw Refusal("\(Text.count(plan.undecided(choices), "file")) would be replaced. Choose Replace or Keep for each one first.") }
        guard plan.writes(choices) > 0 else { throw Refusal("There is nothing to place. Every file is already there or is being kept.") }
        let parcel = try Dir(i.url), root = try Dir(plan.folder)
        guard try Inspector.manifest(parcel, i.manifest.name).1 == i.code else { throw Refusal("The parcel changed after it was checked. Check it again.") }

        var items: [Placement.Item] = [], files: [Manifest.File] = [], old: Int64 = 0
        for r in plan.rows {
            switch r.state {
            case .new: items.append(.init(path: r.file.path, sha256: r.file.sha256, old: nil)); files.append(r.file)
            case .differs(let e) where choices[r.id] == .replace: items.append(.init(path: r.file.path, sha256: r.file.sha256, old: e.sha)); files.append(r.file); old += e.size
            default: break
            }
        }
        let size = files.reduce(0) { $0 + $1.size }
        var made: [String] = []
        for p in Set(files.flatMap { SafePath.parents($0.path) }).sorted(by: { $0.utf8.count < $1.utf8.count }) { if !exists(root, p) { made.append(p) } }
        try Disk.privateFolder(backups); try Disk.room(at: plan.folder, for: size); try Disk.room(at: backups, for: old); meter.expect(size + old * 2)

        var p = Placement(id: UUID(), folder: plan.folder.path, items: items, made: made, kept: plan.differing.count { choices[$0.id] == .keep })
        var entry = Entry(.placed, i, at: now); let safe = home(backups, p.id); try Disk.privateFolder(safe)
        do {
            // Written before the first change, so even a power cut leaves a placement that can be undone.
            entry.placement = p; try save(entry, safe)
            let store = try Dir(safe)
            for (n, x) in items.enumerated() where x.old != nil {
                let (d, leaf) = try root.walk(x.path), b = try store.create("\(n)"); try d.file(leaf).copyAll(to: b)
                guard try b.sum(meter).sha == x.old else { throw Refusal("“\(x.path)” changed after it was compared. Nothing was placed.") }
                try b.sync()
            }
            let steps = items.map { Swapper.Step(path: $0.path, kind: $0.old == nil ? .add : .replace, leaving: $0.old) }
            try Swapper(root, tag: p.tag).run(steps, meter) { n, out in
                let f = files[n], (d, leaf) = try parcel.walk(Manifest.payload + "/" + f.path), source = try d.file(leaf), s = try source.sum(into: out, meter)
                guard s.sha == f.sha256 else { throw Refusal("“\(f.path)” in the parcel changed after it was checked. Nothing was placed.") }
                try out.setMark(source.mark ?? mark(i.url)); try out.setMode(f.executable ? 0o755 : 0o644); out.setModified(f.modified)
            }
            p.finished = true; entry.placement = p; try? save(entry, safe)
            return entry
        } catch {
            // A failed roll-back leaves its record and backups in place.
            if !(error is RollbackFailed) { try? fm.removeItem(at: safe) }
            throw error
        }
    }
    /// The files that are no longer as Cargora placed them. Undo leaves these alone.
    public static func changed(_ p: Placement, _ meter: Meter = Meter()) throws -> [String] { let root = try open(p); return try p.items.filter { try look($0, root, meter) == .changed }.map(\.path) }

    /// Takes added files away and puts replaced ones back. With `leaveChanged` off, any changed file stops it.
    public static func undo(_ p: Placement, backups: URL, leaveChanged: Bool = false, now: Date = Date(), _ meter: Meter = Meter()) throws -> Placement {
        guard p.undone == nil else { throw Refusal("This placement was already undone.") }
        let root = try open(p), safe = home(backups, p.id)
        var steps: [Swapper.Step] = [], from: [Int] = [], left: [String] = []
        for (n, x) in p.items.enumerated() {
            switch try look(x, root, meter) {
            case .placed: steps.append(.init(path: x.path, kind: x.old == nil ? .remove : .replace, leaving: x.sha256)); from.append(n)
            case .gone where x.old != nil: steps.append(.init(path: x.path, kind: .add, leaving: nil)); from.append(n)
            case .changed: left.append(x.path)
            case .gone, .before: break
            }
        }
        if !left.isEmpty, !leaveChanged { throw Refusal("\(Text.count(left.count, "file")) changed since this placement: \(left.prefix(5).joined(separator: ", ")).") }
        let store = steps.contains { $0.kind != .remove } ? try Dir(safe) : nil
        try Swapper(root, tag: "u" + p.tag).run(steps, meter) { n, out in
            let x = p.items[from[n]]; guard let b = try store?.file("\(from[n])") else { throw Refusal("The backup of “\(x.path)” is gone.") }
            try b.copyAll(to: out)
            guard try out.sum(meter).sha == x.old else { throw Refusal("The backup of “\(x.path)” is damaged, so nothing was undone.") }
        }
        Swapper.tidy(root, p.tag, p.items.map(\.path))
        for m in p.made.reversed() { if let (d, leaf) = try? root.walk(m) { d.removeEmpty(leaf) } }
        // Backups of files that were left alone stay, so nothing is lost.
        if left.isEmpty { try? FileManager.default.removeItem(at: safe) }
        var q = p; q.undone = now; q.left = left; return q
    }
    /// Placements that were cut off before they reached the history, for example by a power cut.
    public static func recovered(_ backups: URL, known: Set<UUID>) -> [Entry] {
        ((try? FileManager.default.contentsOfDirectory(at: backups, includingPropertiesForKeys: nil)) ?? []).compactMap { u in
            guard let id = UUID(uuidString: u.lastPathComponent), !known.contains(id), let d = try? Data(contentsOf: u.appendingPathComponent(record)), let e = try? JSONDecoder().decode(Entry.self, from: d), e.placement?.id == id, e.placement!.items.allSatisfy({ SafePath.problem($0.path) == nil }) else { return nil }
            return e
        }
    }
    public static func forget(_ p: Placement, backups: URL) { try? FileManager.default.removeItem(at: home(backups, p.id)) }

    enum Look { case placed, before, gone, changed }
    private static func look(_ x: Placement.Item, _ root: Dir, _ meter: Meter) throws -> Look {
        do {
            let (d, leaf) = try root.walk(x.path); guard let i = try d.info(leaf) else { return .gone }; guard i.kind == .file else { return .changed }
            let s = try d.file(leaf).sum(meter).sha; return s == x.sha256 ? .placed : s == x.old ? .before : .changed
        } catch let e as DiskError { return e.code == ENOENT ? .gone : .changed }
    }
    private static func open(_ p: Placement) throws -> Dir {
        guard let d = try? Dir(URL(fileURLWithPath: p.folder, isDirectory: true)) else { throw Refusal("The folder \(p.folder) is not there. If it is on a drive, connect the drive and try again.") }; return d
    }
    private static func exists(_ root: Dir, _ p: String) -> Bool { guard let (d, leaf) = try? root.walk(p) else { return false }; return (try? d.info(leaf)) != nil }
    private static func mark(_ u: URL) -> Data? { let f = Darwin.open(u.path, O_RDONLY | O_CLOEXEC); return f < 0 ? nil : OpenFile(f, u.lastPathComponent).mark }
    private static func save(_ e: Entry, _ safe: URL) throws { try JSONEncoder().encode(e).write(to: safe.appendingPathComponent(record), options: .atomic) }
}
