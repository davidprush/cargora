// What the Settings tab can do.
import AppKit
import CargoraCore

extension AppModel {
    func setTheme(_ t: Theme) { NSApplication.shared.appearance = t.appearance; settings.theme = t.rawValue }
    func chooseParcelFolder() {
        let o = NSOpenPanel(); o.canChooseFiles = false; o.canChooseDirectories = true; o.canCreateDirectories = true; o.prompt = "Keep parcels here"; o.message = "Choose where new parcels are kept. Parcels you already have stay where they are."
        if o.runModal() == .OK, let u = o.url { setParcelFolder(u) }
    }
    func setParcelFolder(_ u: URL?) {
        if let u {
            guard !KeyNames.isPrivate(path: u.resolvingSymlinksInPath().path) else { return tell("Choose another folder", "Cargora does not write to folders for private keys.") }
            guard FileManager.default.isWritableFile(atPath: u.path) else { return tell("Choose another folder", "\(shortPath(u.path)) cannot be written to.") }
        }
        settings.parcels = u?.path; refresh()
    }
    func showParcels() { if settings.parcels == nil { try? FileManager.default.createDirectory(at: store.parcels, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]) }; show(parcelFolder) }
    func showData() { store.flush(); try? FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]); show(store.folder) }

    // MARK: demo data
    var demoPath: String { store.demo.resolvingSymlinksInPath().path }
    private func isDemo(_ p: String) -> Bool { p == demoPath || p.hasPrefix(demoPath + "/") }
    func addDemo() {
        guard !hasDemo else { return }
        let h = store.demo, b = store.backups, t = now()
        run("Making the demo files", { _ in try Demo.build(in: h, backups: b, now: t) }) { [unowned self] d in
            for e in d.entries { history.add(e) }
            for r in d.routes { _ = try? routes.add(r.from, r.to, demo: true) }
            refresh(); addPicks([d.outgoing]); route = routes.routes.first(where: \.demo)?.id; note = "Install the disk image last."
            say("Demo data added. Settings takes it away again.")
        }
    }
    func removeDemo() {
        guard busy == nil else { return }
        // A demo parcel placed in a real folder can still be undone, so that entry stays.
        let going = history.entries.filter { e in e.placement.map { isDemo($0.folder) || ($0.undone != nil && isDemo(e.path)) } ?? isDemo(e.path) }, ids = Set(going.map(\.id))
        for e in going { if let p = e.placement { Placer.forget(p, backups: store.backups) } }
        history.remove { ids.contains($0.id) }; if routes[route]?.demo == true { route = nil }; routes.removeDemo()
        if let i = inspection, isDemo(i.url.path) { inspection = nil; dropPlan(); target = nil }
        if let t = target, isDemo(t.resolvingSymlinksInPath().path) { target = nil; dropPlan() }
        if picks.contains(where: { isDemo($0.resolvingSymlinksInPath().path) }) { clearPicks() }
        if let i = packed, isDemo(i.url.path) { packed = nil }
        try? FileManager.default.removeItem(at: store.demo); refresh(); say("Demo data removed")
    }
}
