// The row under the tabs: what the tab holds, and what can be done with it.
import SwiftUI
import CargoraCore

struct Strip: View {
    @ObservedObject var m: AppModel
    var body: some View {
        switch m.tab {
        case .pack:
            let g = m.gathered
            Pill(.accent, Text.count(g.items.count, "file").uppercased()); if !g.items.isEmpty { Pill(.plain, Text.size(g.bytes).uppercased()) }; if !g.skipped.isEmpty { Pill(.warn, "\(g.skipped.count) LEFT OUT") }; if g.tooMany { Pill(.bad, "OVER \(Manifest.mostFiles) FILES") }
            Spacer()
            Btn("Clear") { m.clearPicks() }.disabled(m.picks.isEmpty); Btn("Add files…") { m.choosePicks() }; Btn("Pack parcel", .primary) { m.packNow() }.disabled(!m.canPack)
        case .inspect:
            if let i = m.inspection {
                Pill(i.passed ? .good : .bad, i.passed ? "ALL FILES PASS" : "DID NOT PASS")
                ForEach([Verdict.pass, .mismatch, .missing, .extra], id: \.self) { v in if i.count(v) > 0, !(i.passed && v == .pass) { Pill(v.tone, "\(i.count(v)) \(v.label)") } }
                if !i.ignored.isEmpty { Pill(.muted, "\(i.ignored.count) IGNORED").help("Files that macOS added by itself. They are never placed.") }
            } else { Pill(m.refused == nil ? .muted : .bad, m.refused == nil ? "NO PARCEL OPEN" : "REFUSED") }
            Spacer()
            Btn("Open parcel…") { m.chooseParcel() }; Btn("Check again") { if let i = m.inspection { m.open(i.url) } }.disabled(m.inspection == nil); Btn("Place files…", .primary) { m.toPlace() }.disabled(m.inspection?.passed != true)
        case .place:
            if let x = m.plan {
                if x.new > 0 { Pill(.good, "\(x.new) NEW") }; if x.same > 0 { Pill(.muted, "\(x.same) SAME") }; if !x.differing.isEmpty { Pill(.warn, "\(x.differing.count) DIFFER\(x.differing.count == 1 ? "S" : "")") }; if x.blocked > 0 { Pill(.bad, "\(x.blocked) BLOCKED") }
            } else { Pill(m.inspection?.passed == true ? .good : .muted, m.inspection?.passed == true ? "PARCEL PASSED" : "NO CHECKED PARCEL") }
            Spacer()
            Btn("Choose folder…") { m.chooseTarget() }.disabled(m.inspection?.passed != true); Btn(m.plan.map { "Place \(Text.count($0.writes(m.choices), "file"))" } ?? "Place files", .primary) { m.placeNow() }.disabled(!m.canPlace)
        case .routes:
            Pill(.accent, Text.count(m.routes.routes.count, "route").uppercased()); Pill(.good, "NO ADDRESSES")
            Spacer()
            Btn("Remove route") { if let r = m.currentRoute { m.removeRoute(r) } }.disabled(m.currentRoute == nil); Btn("Pack for this route", .primary) { if let r = m.currentRoute { m.packFor(r) } }.disabled(m.currentRoute == nil)
        case .history:
            Pill(.accent, Text.count(m.history.entries.count, "line").uppercased()); if m.history.undoable > 0 { Pill(.plum, "\(m.history.undoable) CAN BE UNDONE") }
            Spacer()
            Btn("Clear history…") { m.askClearHistory() }.disabled(m.history.entries.isEmpty); Btn("Undo placement…", .primary) { if let e = m.currentEntry { m.askUndo(e) } }.disabled(m.currentEntry?.canUndo != true)
        case .settings:
            Pill(.good, "ON THIS MAC ONLY"); if m.hasDemo { Pill(.warn, "DEMO DATA") }
            Spacer()
            Btn("Show data folder") { m.showData() }
        }
    }
}
