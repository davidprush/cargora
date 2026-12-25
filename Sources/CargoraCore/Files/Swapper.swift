// Changes several files as one job: everything is prepared first, and if any step fails every earlier step is put back.
import Foundation

/// The worst case: a job failed and part of it could not be put back. Backups are kept when this happens.
struct RollbackFailed: LocalizedError { let errorDescription: String? }

final class Swapper {
    enum Kind { case add, replace, remove }
    /// `leaving` is the checksum of the file that gives way. If something else turns out to be there, the job is put back.
    struct Step { let path: String, kind: Kind, leaving: String? }
    let root: Dir, tag: String
    private var made: [String] = []
    init(_ root: Dir, tag: String) { self.root = root; self.tag = tag }
    static func temp(_ tag: String, _ i: Int) -> String { ".cargora-\(tag)-\(i)" }

    func run(_ steps: [Step], _ meter: Meter, prepare: (Int, OpenFile) throws -> Void) throws {
        var staged: [Int] = [], done: [Int] = []
        do {
            for (i, s) in steps.enumerated() where s.kind != .remove {
                try makeFolders(s.path)
                let (d, _) = try root.walk(s.path), f = try d.create(Self.temp(tag, i)); staged.append(i)
                try prepare(i, f); try f.sync()
            }
            try meter.add(0)   // the last moment to stop before anything changes
            for (i, s) in steps.enumerated() {
                let (d, leaf) = try root.walk(s.path), t = Self.temp(tag, i)
                switch s.kind { case .add: try d.move(t, leaf); case .replace: try d.swap(t, leaf); case .remove: try d.move(leaf, t) }
                done.append(i)
                if s.kind != .add { guard try d.file(t).sum(meter).sha == s.leaving else { throw Refusal("“\(s.path)” changed while Cargora was working.") } }
            }
        } catch {
            var stuck: [String] = []
            for i in done.reversed() {
                let s = steps[i], t = Self.temp(tag, i)
                do { let (d, leaf) = try root.walk(s.path); switch s.kind { case .add: try d.move(leaf, t); case .replace: try d.swap(t, leaf); case .remove: try d.move(t, leaf) } }
                catch { stuck.append(s.path); staged.removeAll { $0 == i } }
            }
            for i in staged { if let (d, _) = try? root.walk(steps[i].path) { try? d.remove(Self.temp(tag, i)) } }
            for p in made.reversed() { if let (d, leaf) = try? root.walk(p) { d.removeEmpty(leaf) } }
            if !stuck.isEmpty { throw RollbackFailed(errorDescription: "\(error.localizedDescription) These could not be put back: \(stuck.prefix(5).joined(separator: ", ")). Their earlier contents are beside them in hidden files that start with .cargora-\(tag).") }
            throw error
        }
        Self.tidy(root, tag, steps.map(\.path))
    }
    private func makeFolders(_ path: String) throws {
        for p in SafePath.parents(path) { let (d, leaf) = try root.walk(p); if try d.info(leaf) == nil { try d.make(leaf); made.append(p) } }
    }
    static func tidy(_ root: Dir, _ tag: String, _ paths: [String]) { for (i, p) in paths.enumerated() { if let (d, _) = try? root.walk(p) { try? d.remove(temp(tag, i)) } } }
}
