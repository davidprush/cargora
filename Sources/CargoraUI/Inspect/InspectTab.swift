// Every file in a parcel against its manifest. Nothing can be placed from here until all of them pass.
import SwiftUI
import CargoraCore

struct InspectTab: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    var body: some View {
        if let i = m.inspection { Flex.across { files(i).flex(1.25); Flex { about(i).flex(1); detail.fixed(236) }.flex(1) } }
        else {
            Panel("PARCEL", m.refused == nil ? "" : "REFUSED") {
                if let r = m.refused { Empty(r.name, r.why) { Btn("Open another parcel…", .primary) { m.chooseParcel() }.padding(.top, 4) } }
                else { Empty("No parcel open", "Open a parcel to check every file against its manifest. Nothing is copied while you look.") { Btn("Open parcel…", .primary) { m.chooseParcel() }.padding(.top, 4) } }
            }
        }
    }
    func files(_ i: Inspection) -> some View {
        let bad = i.rows.count - i.count(.pass)
        return Panel("FILES", inset: false, extra: { Segments(["ALL \(i.rows.count)", "PROBLEMS \(bad)"], m.onlyProblems ? 1 : 0) { m.onlyProblems = $0 == 1 } }) {
            if m.shownRows.isEmpty { Empty("No problems", "Every file matches the manifest.") }
            else {
                let now = m.currentRow?.id
                Rows { ForEach(m.shownRows) { r in
                    Row(lit: r.id == now) { m.row = r.id } _: { Pill(r.verdict.tone, r.verdict.label).frame(width: 88, alignment: .leading); PathText(r.path); Spacer(minLength: 6); Note(Text.size(r.foundSize ?? r.size)).fixedSize() }
                } }
            }
        }
    }
    func about(_ i: Inspection) -> some View {
        let x = i.manifest, route = [x.from, x.to].filter { !$0.isEmpty }.joined(separator: " → ")
        return Panel("PARCEL", Text.count(x.files.count, "file").uppercased() + " · " + Text.size(x.bytes).uppercased()) {
            VStack(alignment: .leading, spacing: 7) {
                Text(x.name).font(.ui(17, .bold)).foregroundStyle(p.tx).lineLimit(1)
                Fact("ROUTE", route.isEmpty ? "none" : route, route.isEmpty ? .muted : .text); Fact("PACKED", fullDate(x.created)); Fact("KEPT IN", shortPath(i.url.path))
                if x.note.isEmpty { Fact("NOTE", "none", .muted); Spacer(minLength: 0) } else { CodeView("Note", reading: x.note).frame(minHeight: 34, maxHeight: .infinity).boxed(p) }
                Sum("PARCEL CODE · THE SAME WHERE IT WAS PACKED", i.code, .cyan).help("The SHA-256 of the manifest. If the code matches the one shown where the parcel was packed, it lists the same files.")
            }
        }
    }
    @ViewBuilder var detail: some View {
        if let r = m.currentRow {
            Panel("FILE", (r.path as NSString).lastPathComponent) {
                VStack(alignment: .leading, spacing: 9) {
                    DotLine(r.verdict.tone, r.why)
                    Sum("IN THE MANIFEST", r.expected, none: "not listed"); Sum("IN THE PARCEL", r.found, r.verdict == .pass ? .good : .bad, none: r.verdict == .missing ? "no file" : "not read"); Spacer(minLength: 0)
                }
            }
        } else { Panel("FILE") { Empty("No file chosen", "Choose a file to see both checksums.") } }
    }
}
