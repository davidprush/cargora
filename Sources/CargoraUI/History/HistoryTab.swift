// What was packed, checked and placed on this Mac, newest first.
import SwiftUI
import CargoraCore

extension Entry {
    var tone: Tone { switch kind { case .packed: .accent; case .verified: passed ? .good : .bad; case .placed: placement?.undone != nil ? .muted : placement?.finished == false ? .warn : .plum } }
    var label: String { switch kind { case .packed: "PACKED"; case .verified: passed ? "PASSED" : "FAILED"; case .placed: placement?.undone != nil ? "UNDONE" : placement?.finished == false ? "CUT OFF" : "PLACED" } }
    var brief: String {
        switch kind {
        case .packed: Text.count(files, "file")
        case .verified: passed ? Text.count(files, "file") : [(mismatch, "mismatch"), (missing, "missing"), (extra, "extra")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: ", ")
        case .placed: placement.map { "\($0.added) added, \($0.replaced) replaced" } ?? ""
        }
    }
    /// Stands in for the brief when there is no room for all of it. The details card always has the whole line.
    var short: String { kind == .verified && !passed ? Text.count(mismatch + missing + extra, "problem") : Text.count(files, "file") }
}
struct HistoryTab: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    var body: some View { Flex.across { list.flex(1.4); detail.flex(1) } }
    var list: some View {
        Panel("HISTORY", "NEWEST FIRST", inset: false) {
            if m.history.entries.isEmpty { Empty("Nothing yet", "Parcels you pack, check and place are listed here. A placement can be undone.") }
            else {
                let now = m.now(), current = m.currentEntry?.id
                Rows { ForEach(m.history.entries) { e in
                    Row(lit: e.id == current) { m.entry = e.id } _: {
                        Pill(e.tone, e.label).frame(width: 84, alignment: .leading)
                        // The counts are never cut. With too little room they get shorter, and only then does a long name end in dots.
                        ViewThatFits(in: .horizontal) { line(e, e.brief).fixedSize(); line(e, e.short) }.frame(maxWidth: .infinity, alignment: .leading).help(e.name + ", " + e.brief)
                        Note(clock(e.date, now)).fixedSize()
                    }
                } }
            }
        }
    }
    func line(_ e: Entry, _ brief: String) -> some View { HStack(spacing: 10) { Text(e.name).font(.ui(13.4, .semibold)).foregroundStyle(p.tx).lineLimit(1); Note(brief).whole(brief).layoutPriority(1) } }
    @ViewBuilder var detail: some View {
        if let e = m.currentEntry { Flex { if let x = e.placement { about(e).fixed(276); files(x).flex(1) } else { about(e).flex(1) } } }
        else { Panel("DETAILS") { Empty("Nothing to show", "Choose a line to see its details.") } }
    }
    func about(_ e: Entry) -> some View {
        Panel(e.label, fullDate(e.date).uppercased()) {
            VStack(alignment: .leading, spacing: 8) {
                Text(e.name).font(.ui(17, .bold)).foregroundStyle(p.tx).lineLimit(1)
                Fact("ROUTE", e.route.isEmpty ? "none" : e.route, e.route.isEmpty ? .muted : .text); Fact("CONTENTS", Text.count(e.files, "file") + ", " + Text.size(e.bytes))
                if e.kind == .verified { Fact("RESULT", e.passed ? "every file matched" : e.brief, e.passed ? .good : .bad) }
                Fact("PARCEL", shortPath(e.path)); if let x = e.placement { Fact("PLACED IN", shortPath(x.folder)) }
                Sum("PARCEL CODE", e.code, .cyan); Spacer(minLength: 0)
                if e.placement == nil { HStack(spacing: 8) { Btn(e.kind == .packed ? "Check it" : "Check again") { m.open(URL(fileURLWithPath: e.path, isDirectory: true)) }; Btn("Show in Finder") { m.show(URL(fileURLWithPath: e.path, isDirectory: true)) }; Spacer(minLength: 0) } }
            }
        }
    }
    func files(_ x: Placement) -> some View {
        Panel("PLACED FILES", x.undone.map { "UNDONE " + clock($0, m.now()).uppercased() } ?? (x.finished ? "" : "CUT OFF BEFORE THE END"), inset: false, extra: { if x.undone == nil { Note(x.replaced > 0 ? "BACKUPS KEPT" : "NO BACKUPS NEEDED", .good) } }) {
            Rows { ForEach(x.items, id: \.path) { i in
                HStack(spacing: 10) { Pill(x.left.contains(i.path) ? .warn : i.old == nil ? .good : .warn, x.left.contains(i.path) ? "LEFT" : i.old == nil ? "ADDED" : "REPLACED").frame(width: 88, alignment: .leading); PathText(i.path); Spacer(minLength: 0) }
                    .padding(.horizontal, 12).frame(height: 34).overlay(alignment: .bottom) { p.bd.opacity(0.55).frame(height: 1) }
            } }
        }
    }
}
