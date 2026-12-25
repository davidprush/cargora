// Choose files, see what is left out, name the parcel, pack it.
import SwiftUI
import CargoraCore

struct PackTab: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    var body: some View {
        Flex.across {
            Flex { files.flex(1.7); skipped.flex(1) }.flex(1.25)
            Flex { parcel.flex(1.45); if m.packed != nil { result.flex(1) } else { rules.flex(0.8) } }.flex(1)
        }
    }
    var files: some View {
        Panel("FILES TO PACK", m.gathering ? "LISTING…" : m.gathered.items.isEmpty ? "" : "COPIED, NEVER MOVED", inset: false) {
            if m.picks.isEmpty {
                Empty("Nothing chosen yet", "Drop files or a folder here, or choose them. Your originals stay where they are.") {
                    HStack(spacing: 9) { Btn("Choose files…", .primary) { m.choosePicks() }; if !m.hasDemo { Btn("Try it with demo files") { m.addDemo() } } }.padding(.top, 4)
                }
            } else if m.gathered.items.isEmpty { Empty(m.gathering ? "Listing the files…" : "No files to pack", m.gathering ? "" : "What was chosen is empty, or everything in it was left out.") }
            else {
                Rows { ForEach(m.gathered.items) { i in
                    HStack(spacing: 10) {
                        PathText(i.path); Spacer(minLength: 6); Note(Text.size(i.size)).fixedSize()
                        Button { m.leaveOut(i) } label: { Image(systemName: "xmark").font(.system(size: 10.5, weight: .bold)).foregroundStyle(p.t2).frame(width: 22, height: 26).contentShape(Rectangle()) }.buttonStyle(.plain).help("Leave this file out").accessibilityLabel("Leave out \(i.path)")
                    }.padding(.leading, 14).padding(.trailing, 8).frame(height: 34).overlay(alignment: .bottom) { p.bd.opacity(0.55).frame(height: 1) }
                } }
            }
        }
    }
    var skipped: some View {
        Panel("LEFT OUT", m.gathered.skipped.isEmpty ? "" : "NOT IN THE PARCEL", inset: false) {
            if m.gathered.skipped.isEmpty { Empty(m.picks.isEmpty ? "Keys and passwords stay out" : "Nothing was left out", m.picks.isEmpty ? "Files that look like private keys or saved passwords are skipped and listed here." : "No key-like files, links or unreadable files were found.") }
            else {
                Rows { ForEach(m.gathered.skipped) { s in
                    HStack(spacing: 10) {
                        Pill(s.optional ? .warn : .muted, s.optional ? "KEY-LIKE" : "SKIPPED").frame(width: 84, alignment: .leading)
                        PathText(s.path).layoutPriority(1); Text(s.reason).font(.ui(12.5)).foregroundStyle(p.t2).lineLimit(1).help(s.reason); Spacer(minLength: 4)
                        if s.optional { Button { m.askInclude(s) } label: { Text("Include…").font(.ui(12.5, .semibold)).foregroundStyle(p.ac).contentShape(Rectangle()) }.buttonStyle(.plain).fixedSize().accessibilityLabel("Include \(s.path)") }
                    }.padding(.horizontal, 12).frame(height: 34).overlay(alignment: .bottom) { p.bd.opacity(0.55).frame(height: 1) }
                } }
            }
        }
    }
    var parcel: some View {
        Panel("PARCEL", m.gathered.items.isEmpty ? "" : Text.size(m.gathered.bytes).uppercased()) {
            VStack(alignment: .leading, spacing: 7) {
                Caption("NAME"); Field("Parcel name", $m.name) { m.packNow() }
                HStack { Caption("ROUTE"); Spacer(); Caption("A LABEL ONLY") }.padding(.top, 3)
                Pick(m.routes[m.route]?.label ?? "No route", wide: true) {
                    Button("No route") { m.route = nil }
                    ForEach(m.routes.routes) { r in Button(r.label) { m.route = r.id } }
                    Divider(); Button("Edit routes…") { m.go(.routes) }
                }
                HStack { Caption("NOTE"); Spacer(); if m.note.count > 1800 { Note("\(m.note.count) of 2000", m.note.count > 2000 ? .bad : .warn) } else { Caption("OPTIONAL") } }.padding(.top, 3)
                CodeView("Note", $m.note).frame(maxHeight: .infinity).boxed(p)
            }
        }
    }
    var rules: some View {
        Panel("WHAT PACKING DOES", "ON THIS MAC") {
            VStack(alignment: .leading, spacing: 9) {
                DotLine(.accent, "Copies each file and records its SHA-256"); DotLine(.accent, "Reads the parcel back to check it"); DotLine(.good, "Sends nothing. You move the parcel yourself"); DotLine(.warn, "Parcels are not encrypted"); Spacer(minLength: 0)
            }
        }
    }
    @ViewBuilder var result: some View {
        if let i = m.packed {
            Panel("PACKED", Text.count(i.manifest.files.count, "file").uppercased(), chosen: true) {
                VStack(alignment: .leading, spacing: 9) {
                    PathText(i.url.lastPathComponent); Sum("PARCEL CODE", i.code, .cyan)
                    HStack(spacing: 8) { Btn("Show in Finder", .primary) { m.show(i.url) }; Btn("Check it") { m.open(i.url) }; Spacer(minLength: 0) }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}
