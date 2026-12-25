// What the Inspect tab can do.
import AppKit
import CargoraCore

extension AppModel {
    func chooseParcel() {
        let o = NSOpenPanel(); o.canChooseFiles = true; o.canChooseDirectories = true; o.prompt = "Check"; o.message = "Choose a parcel. Its name ends in .cargora."
        if o.runModal() == .OK, let u = o.url { open(u) }
    }
    /// Reads and checks a parcel. Nothing is copied out of it.
    func open(_ u: URL) {
        guard busy == nil else { return }
        tab = .inspect; let t = now()
        run("Checking the parcel", { try Inspector.inspect(u, $0) }, failed: { [unowned self] why in
            inspection = nil; dropPlan(); refused = (u.lastPathComponent, why); refresh()
        }) { [unowned self] i in
            let again = inspection?.url == i.url
            inspection = i; refused = nil; onlyProblems = false; row = (i.rows.first { $0.verdict != .pass } ?? i.rows.first)?.id
            dropPlan(); if !again { target = nil }
            history.add(Entry(.verified, i, at: t)); refresh(); if i.passed, target != nil { makePlan() }
        }
    }
    var shownRows: [Inspection.Row] { guard let i = inspection else { return [] }; return onlyProblems ? i.rows.filter { $0.verdict != .pass } : i.rows }
    var currentRow: Inspection.Row? { shownRows.first { $0.id == row } ?? shownRows.first }
    func toPlace() { guard inspection?.passed == true else { return }; tab = .place }
}
