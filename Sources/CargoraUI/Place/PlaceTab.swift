// Where verified files would go, and what is already there. Every replacement is chosen by hand.
import SwiftUI
import CargoraCore

struct PlaceTab: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    var body: some View {
        if m.inspection?.passed != true {
            Panel("PLACE FILES", "LOCKED") {
                if let i = m.inspection { Empty("“\(i.manifest.name)” did not pass", "\(Text.count(i.rows.count - i.count(.pass), "file")) did not match the manifest, so nothing in this parcel can be placed. Ask for the parcel again.") { Btn("See the problems", .primary) { m.onlyProblems = true; m.go(.inspect) }.padding(.top, 4) } }
                else { Empty("No checked parcel", "Open a parcel first. Once every file passes, choose where the files should go.") { Btn("Open parcel…", .primary) { m.chooseParcel() }.padding(.top, 4) } }
            }
        } else if let x = m.plan { Flex.across { list(x).flex(1.25); Flex { folder(x).flex(1); compare(x).fixed(282) }.flex(1) } }
        else {
            Panel("PLACE FILES", "NOTHING IS COPIED YET") {
                Empty(m.planProblem == nil ? "Choose a folder" : "That folder cannot be used", m.planProblem ?? "Cargora compares the parcel with the folder and shows what would change before it copies anything.") { Btn("Choose folder…", .primary) { m.chooseTarget() }.padding(.top, 4) }
            }
        }
    }
    func list(_ x: Plan) -> some View {
        Panel("FILES", x.differing.isEmpty ? "NOTHING IS REPLACED" : "", inset: false, extra: { if !x.differing.isEmpty { HStack(spacing: 8) { small("Keep all") { m.decideAll(.keep) }; small("Replace all") { m.decideAll(.replace) } } } }) {
            let now = m.currentPlanRow?.id
            Rows { ForEach(x.rows) { r in
                Row(lit: r.id == now) { m.planRow = r.id } _: {
                    let s = state(r); Pill(s.0, s.1).frame(width: 88, alignment: .leading); PathText(r.id); Spacer(minLength: 6)
                    if case .differs = r.state { Segments(["KEEP", "REPLACE"], m.choices[r.id] == .keep ? 0 : m.choices[r.id] == .replace ? 1 : -1) { m.decide(r, $0 == 0 ? .keep : .replace) }.fixedSize() } else { Note(Text.size(r.file.size)).fixedSize() }
                }
            } }
        }
    }
    func small(_ t: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Text(t).font(.ui(12.5, .semibold)).foregroundStyle(p.ac).contentShape(Rectangle()) }.buttonStyle(.plain).fixedSize() }
    func state(_ r: Plan.Row) -> (Tone, String) { switch r.state { case .new: (.good, "NEW"); case .same: (.muted, "SAME"); case .differs: (.warn, "DIFFERS"); case .blocked: (.bad, "BLOCKED") } }
    func folder(_ x: Plan) -> some View {
        Panel("DESTINATION", x.folder.lastPathComponent.uppercased()) {
            VStack(alignment: .leading, spacing: 8) {
                PathText(shortPath(x.folder.path))
                let n = x.undecided(m.choices), hidden = x.rows.count { $0.id.split(separator: "/").contains { $0.hasPrefix(".") } }
                if x.blocked > 0 { DotLine(.bad, "\(Text.count(x.blocked, "file")) cannot go here. Choose another folder, or clear the way in Finder.") }
                else if n > 0 { DotLine(.warn, "\(Text.count(n, "file")) already there with other contents. Choose Keep or Replace.") }
                else if x.writes(m.choices) == 0 { DotLine(.good, x.same == x.rows.count ? "Every file is already here with the same contents." : "Nothing to copy with these choices.") }
                else { DotLine(.good, "\(Text.count(x.writes(m.choices), "file")) ready to place. Replaced files are backed up first.") }
                if hidden > 0 { DotLine(.warn, "\(Text.count(hidden, "file")) with a hidden name. Finder will not show \(hidden == 1 ? "it" : "them").") }
                Spacer(minLength: 0)
                if let e = m.lastPlaced { HStack(spacing: 8) { Btn("Show in Finder") { m.show(x.folder) }; Btn("Undo placement…") { m.askUndo(e) }; Spacer(minLength: 0) } }
                else { HStack(spacing: 8) { Btn("Compare again") { m.makePlan() }; Spacer(minLength: 0) } }
            }
        }
    }
    func facts(_ t: String, _ size: Int64, _ d: Date) -> String { "\(t) · \(Text.size(size)) · \(stamp(d, m.now()))".uppercased() }
    @ViewBuilder func compare(_ x: Plan) -> some View {
        if let r = m.currentPlanRow {
            Panel("COMPARE", state(r).1) {
                VStack(alignment: .leading, spacing: 9) {
                    PathText(r.id)
                    switch r.state {
                    case .differs(let e):
                        Sum(facts("IN FOLDER", e.size, e.modified), e.sha, .warn)
                        Sum(facts("IN PARCEL", r.file.size, r.file.modified), r.file.sha256, .good)
                        HStack(spacing: 8) { Btn("Keep the one there", m.choices[r.id] == .keep ? .primary : .plain) { m.decide(r, .keep) }; Btn("Replace it", m.choices[r.id] == .replace ? .primary : .plain) { m.decide(r, .replace) }; Spacer(minLength: 0) }
                    case .new: Sum("IN THE FOLDER NOW", nil, none: "no file"); Sum("IN THE PARCEL · " + Text.size(r.file.size).uppercased(), r.file.sha256, .good); DotLine(.good, "This file is new here. Nothing is replaced.")
                    case .same: Sum("IN THE FOLDER NOW", r.file.sha256, .good); Sum("IN THE PARCEL", r.file.sha256, .good); DotLine(.good, "The same file is already here, so it is left alone.")
                    case .blocked(let why): Sum("IN THE PARCEL · " + Text.size(r.file.size).uppercased(), r.file.sha256); DotLine(.bad, why)
                    }
                    Spacer(minLength: 0)
                }
            }
        } else { Panel("COMPARE") { Empty("No file chosen", "Choose a file to compare it.") } }
    }
}
