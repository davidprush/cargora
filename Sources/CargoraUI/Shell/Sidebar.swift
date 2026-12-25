// The parcels this Mac knows about, on every tab. Choosing one checks it.
import SwiftUI
import CargoraCore

struct Sidebar: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    var body: some View {
        let q = m.filter.trimmingCharacters(in: .whitespaces), all = m.parcels.filter { q.isEmpty || Text.matches(q, $0.name) }
        VStack(alignment: .leading, spacing: 9) {
            HStack { Text("PARCELS").font(.mono(11.5, .semibold)).foregroundStyle(p.ac); Spacer(); Note("\(m.parcels.count)") }
            if p.mac {
                VStack(spacing: 4) { Field("Filter parcels", $m.filter, icon: true); list(all) }.padding(8)
                    .background(p.card).clipShape(RoundedRectangle(cornerRadius: p.round, style: .continuous)).overlay(RoundedRectangle(cornerRadius: p.round, style: .continuous).strokeBorder(p.hair, lineWidth: p.hairline))
            } else { Field("Filter parcels", $m.filter, icon: true); list(all) }
            p.bd.frame(height: 1)
            Note("Kept on this Mac only")
            HStack(spacing: 8) { Btn("Pack…", p.mac ? .primary : .plain, wide: true) { m.go(.pack); m.choosePicks() }; Btn("Open parcel…", wide: true) { m.chooseParcel() } }
        }.padding(12).background(p.mac ? p.dim.opacity(0.35) : .clear)
    }
    @ViewBuilder func list(_ all: [ParcelRef]) -> some View {
        let none = m.parcels.isEmpty ? "Parcels you pack or open show here." : "No parcel has that name."
        if p.mac, all.isEmpty { Text(none).font(.ui(13)).foregroundStyle(p.t2).multilineTextAlignment(.center).padding(.horizontal, 14).frame(maxWidth: .infinity, maxHeight: .infinity) }
        else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    group("Kept here", all.filter(\.own)); group("Opened from elsewhere", all.filter { !$0.own })
                    if all.isEmpty { Text(none).font(.ui(13)).foregroundStyle(p.t2).padding(.top, 8) }
                }
            }.frame(maxHeight: .infinity)
        }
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
            }.padding(.leading, 10).padding(.trailing, 4).frame(height: 42).background(lit ? p.sel : .clear).overlay(alignment: .leading) { if lit { p.ac.frame(width: 3) } }.contentShape(Rectangle())
        }.buttonStyle(.plain).help(r.url.lastPathComponent).accessibilityLabel("Check \(r.name)").draggable(r.url)
            .contextMenu { Button("Show in Finder") { m.show(r.url) } }
    }
}
