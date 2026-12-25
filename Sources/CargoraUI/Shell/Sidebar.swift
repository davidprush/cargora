// The parcels this Mac knows about, on every tab. Choosing one checks it.
import SwiftUI
import CargoraCore

struct Sidebar: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    var body: some View {
        let q = m.filter.trimmingCharacters(in: .whitespaces), all = m.parcels.filter { q.isEmpty || Text.matches(q, $0.name) }
        VStack(alignment: .leading, spacing: 9) {
            HStack { Text("PARCELS").font(.mono(11.5, .semibold)).foregroundStyle(p.ac); Spacer(); Note("\(m.parcels.count)") }.backed(p)
            Field("Filter parcels", $m.filter, icon: true)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    group("Kept here", all.filter(\.own)); group("Opened from elsewhere", all.filter { !$0.own })
                    if all.isEmpty { Text(m.parcels.isEmpty ? "Parcels you pack or open show here." : "No parcel has that name.").font(.ui(13)).foregroundStyle(p.t2).padding(.horizontal, 5).padding(.vertical, 2).background(RoundedRectangle(cornerRadius: 5).fill(p.back)).padding(.horizontal, -5).padding(.top, 6) }
                }
            }.frame(maxHeight: .infinity)
            p.bd.frame(height: 1)
            Note("Kept on this Mac only").backed(p)
            HStack(spacing: 8) { Btn("Pack…", wide: true) { m.go(.pack); m.choosePicks() }; Btn("Open parcel…", wide: true) { m.chooseParcel() } }
        }.padding(12)
    }
    @ViewBuilder func group(_ t: String, _ r: [ParcelRef]) -> some View {
        if !r.isEmpty { Text(t).font(.ui(13.4, .semibold)).foregroundStyle(p.tx).lineLimit(1).frame(height: 28); ForEach(r) { row($0) } }
    }
    func row(_ r: ParcelRef) -> some View {
        let lit = m.inspection?.url == r.url, ok = m.lastCheck(r)
        return Button { m.open(r.url) } label: {
            HStack(spacing: 8) {
                Dot(ok == nil ? .muted : ok! ? .good : .bad)
                VStack(alignment: .leading, spacing: 1) { Text(r.name).font(.ui(13, .medium)).foregroundStyle(p.tx).lineLimit(1); Text(Text.count(r.files, "file") + (ok == nil ? (m.packedHere(r) ? ", packed here" : ", not checked") : ok! ? ", passed" : ", failed")).font(.ui(12)).foregroundStyle(p.t2).lineLimit(1) }
                Spacer(minLength: 0)
            }.padding(.leading, 10).padding(.trailing, 4).frame(height: 42).background(lit ? p.sel : p.back).overlay(alignment: .leading) { if lit { p.ac.frame(width: 3) } }.contentShape(Rectangle())
        }.buttonStyle(.plain).help(r.url.lastPathComponent).accessibilityLabel("Check \(r.name)").draggable(r.url)
            .contextMenu { Button("Show in Finder") { m.show(r.url) } }
    }
}
