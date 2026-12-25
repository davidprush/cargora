// What the Place tab can do.
import AppKit
import CargoraCore

extension AppModel {
    func dropPlan() { plan = nil; planProblem = nil; choices = [:]; planRow = nil }
    func chooseTarget() {
        guard inspection?.passed == true else { return }
        let o = NSOpenPanel(); o.canChooseFiles = false; o.canChooseDirectories = true; o.canCreateDirectories = true; o.prompt = "Compare"; o.message = "Choose where the files should go. Nothing is copied yet."
        if o.runModal() == .OK, let u = o.url { setTarget(u) }
    }
    func setTarget(_ u: URL) { target = u; makePlan() }
    /// Compares the parcel with the folder. Choices already made stay only while the file they were made for is the same.
    func makePlan() {
        guard let i = inspection, i.passed, let u = target else { return }
        let before = plan, made = choices
        run("Comparing with the folder", { try Plan.make(i, in: u, $0) }, failed: { [unowned self] why in dropPlan(); planProblem = why }) { [unowned self] p in
            plan = p; planProblem = nil
            choices = p.folder == before?.folder ? made.filter { k, _ in p.rows.first { $0.id == k }.map { r in before?.rows.first { $0.id == k } == r } ?? false } : [:]
            if planRow == nil || !p.rows.contains(where: { $0.id == planRow }) { planRow = (p.differing.first ?? p.rows.first)?.id }
        }
    }
    var currentPlanRow: Plan.Row? { plan?.rows.first { $0.id == planRow } ?? plan?.rows.first }
    func decide(_ r: Plan.Row, _ d: Decision) { choices[r.id] = d; planRow = r.id }
    func decideAll(_ d: Decision) { for r in plan?.differing ?? [] { choices[r.id] = d } }
    var canPlace: Bool { busy == nil && (plan?.isReady(choices) ?? false) }
    func placeNow() {
        guard canPlace, let p = plan else { return }
        let c = choices, b = store.backups, t = now()
        run("Placing", { try Placer.place(p, c, backups: b, now: t, $0) }, failed: { [unowned self] why in tell("Nothing was placed", why); makePlan() }) { [unowned self] e in
            history.add(e); entry = e.id; store.flush(); say("Placed \(Text.count(e.placement!.items.count, "file"))"); makePlan()
        }
    }
    /// The newest placement of the open parcel in the chosen folder, while it can be undone.
    var lastPlaced: Entry? { guard let p = plan else { return nil }; return history.entries.first { $0.canUndo && $0.code == p.inspection.code && $0.placement?.folder == p.folder.path } }
}
