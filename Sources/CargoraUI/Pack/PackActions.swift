// What the Pack tab can do.
import AppKit
import CargoraCore

extension AppModel {
    func choosePicks() {
        let o = NSOpenPanel(); o.canChooseFiles = true; o.canChooseDirectories = true; o.allowsMultipleSelection = true; o.prompt = "Add"; o.message = "Choose files or folders to pack. They are copied, never moved."
        if o.runModal() == .OK { addPicks(o.urls) }
    }
    func addPicks(_ u: [URL]) {
        let new = u.map(\.standardizedFileURL).filter { n in !picks.contains { $0.path == n.path } }
        for n in new { leave = leave.filter { $0 != n.path && !$0.hasPrefix(n.path + "/") } }
        picks += new; packed = nil; tab = .pack
        if name.isEmpty, let f = picks.first { name = Text.line(f.hasDirectoryPath ? f.lastPathComponent : f.deletingPathExtension().lastPathComponent, 100) }
        gather()
    }
    func clearPicks() { picks = []; include = []; leave = []; name = ""; note = ""; route = nil; gather() }
    func leaveOut(_ i: Gathered.Item) { include.remove(i.source.path); leave.insert(i.source.path); picks.removeAll { $0.path == i.source.path }; gather() }
    func askInclude(_ s: Gathered.Skip) {
        dialog = Dialog(title: "Pack “\((s.path as NSString).lastPathComponent)” anyway?", text: "It was skipped because it looks like a key or a saved password (\(s.reason)). Anyone who gets the parcel can read it. Parcels are not encrypted.", ok: "Pack it anyway", bad: true) { [unowned self] in include.insert(s.source.path); gather() }
    }
    /// Lists the chosen files again, away from the window. A newer request makes an older one count for nothing.
    func gather() {
        gatherRound += 1; let round = gatherRound, p = picks, i = include, l = leave
        if p.isEmpty { gathered = Gathered(); gathering = false; return }
        gathering = true
        Task { let g = await Task.detached { Gathered.scan(p, include: i, leave: l) }.value; if round == gatherRound { gathered = g; gathering = false } }
    }
    var canPack: Bool { busy == nil && !gathering && !gathered.items.isEmpty && !gathered.tooMany && !Text.line(name, 100).isEmpty && note.count <= 2000 }
    func packNow() {
        guard canPack else { return }
        let r = routes[route], o = Order(name: name, note: note.trimmingCharacters(in: .whitespacesAndNewlines), from: r?.from ?? "", to: r?.to ?? "", items: gathered.items), f = parcelFolder, t = now()
        run("Packing", { try Packer.pack(o, into: f, now: t, $0) }) { [unowned self] i in
            history.add(Entry(.packed, i, at: t)); clearPicks(); packed = i; refresh(); say("Packed \(Text.count(i.manifest.files.count, "file"))")
        }
    }
    /// Shows a file or folder in Finder. It is never opened.
    func show(_ u: URL) { if FileManager.default.fileExists(atPath: u.path) { NSWorkspace.shared.activateFileViewerSelecting([u]) } else { tell("It is not there any more", shortPath(u.path)) } }
}
