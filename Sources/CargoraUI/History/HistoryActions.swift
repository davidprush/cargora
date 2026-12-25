// What the History tab can do.
import Foundation
import CargoraCore

extension AppModel {
    var currentEntry: Entry? { history[entry] ?? history.entries.first }
    func askUndo(_ e: Entry) {
        guard let p = e.placement, p.undone == nil else { return }
        run("Comparing with the folder", { try Placer.changed(p, $0) }) { [unowned self] changed in
            let what = [p.added > 0 ? "\(Text.count(p.added, "file")) Cargora added will be removed" : "", p.replaced > 0 ? "\(Text.count(p.replaced, "earlier file")) will be put back" : ""].filter { !$0.isEmpty }.joined(separator: ", and ")
            let left = changed.isEmpty ? "" : "\n\nThese changed since they were placed and will be left as they are: \(changed.prefix(6).joined(separator: ", "))\(changed.count > 6 ? " and \(changed.count - 6) more" : "")."
            dialog = Dialog(title: "Undo this placement?", text: "In \(shortPath(p.folder)), \(what)." + left, ok: "Undo placement", bad: true) { [unowned self] in undo(p, leaveChanged: !changed.isEmpty) }
        }
    }
    func undo(_ p: Placement, leaveChanged: Bool) {
        let b = store.backups, t = now()
        run("Undoing", { try Placer.undo(p, backups: b, leaveChanged: leaveChanged, now: t, $0) }, failed: { [unowned self] why in tell("Nothing was undone", why) }) { [unowned self] q in
            history.update(q); store.flush(); say("Undone"); if plan != nil { makePlan() }
        }
    }
    func askClearHistory() {
        let n = history.undoable
        dialog = Dialog(title: "Clear the history?", text: "The list is emptied. Parcels and placed files stay where they are." + (n > 0 ? "\n\n\(Text.count(n, "placement")) can still be undone. The backups are deleted with the list, so that will no longer be possible." : ""), ok: "Clear history", bad: true) { [unowned self] in
            for e in history.entries { if let p = e.placement { Placer.forget(p, backups: store.backups) } }
            history.remove { _ in true }; entry = nil; refresh()
        }
    }
}
