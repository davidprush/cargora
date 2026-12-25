// Labels for where parcels come from and go to. Words only.
import SwiftUI
import CargoraCore

struct RoutesTab: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    var body: some View { Flex.across { Flex { list.flex(1); add.fixed(172) }.flex(1); detail.flex(1.25) } }
    var list: some View {
        Panel("ROUTES", "LABELS ONLY", inset: false) {
            if m.routes.routes.isEmpty { Empty("No routes yet", "A route is an optional label, such as Studio → Workshop. It is written on the parcel and connects to nothing.") }
            else {
                let now = m.currentRoute?.id
                Rows { ForEach(m.routes.routes) { r in
                    Row(lit: r.id == now) { m.shownRoute = r.id } _: {
                        Text(r.from).font(.ui(13.6, .semibold)).foregroundStyle(p.tx).lineLimit(1); Image(systemName: "arrow.right").font(.system(size: 11, weight: .bold)).foregroundStyle(p.ac).accessibilityLabel("to"); Text(r.to).font(.ui(13.6, .semibold)).foregroundStyle(p.tx).lineLimit(1)
                        Spacer(minLength: 6); Note(Text.count(m.parcels(on: r).filter { $0.kind == .packed }.count, "parcel")).fixedSize()
                    }
                } }
            }
        }
    }
    var add: some View {
        Panel("NEW ROUTE") {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) { Field("From, such as Studio", $m.from) { m.addRoute() }; Image(systemName: "arrow.right").font(.system(size: 12, weight: .bold)).foregroundStyle(p.ac).accessibilityHidden(true); Field("To, such as Workshop", $m.to) { m.addRoute() } }
                if let w = m.routeProblem { Text(w).font(.ui(13, .semibold)).foregroundStyle(p.rd).lineLimit(2) } else { Text("Type plain names. Cargora does not look for or contact either place.").font(.ui(13)).foregroundStyle(p.t2).lineLimit(2) }
                Spacer(minLength: 0)
                HStack { Spacer(); Btn("Add route", .primary) { m.addRoute() }.disabled(m.from.trimmingCharacters(in: .whitespaces).isEmpty || m.to.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
        }
    }
    @ViewBuilder var detail: some View {
        if let r = m.currentRoute {
            let e = m.parcels(on: r)
            Flex { label(r, e).fixed(160); onRoute(r, e).flex(1) }
        } else { Panel("ON THIS ROUTE") { Empty("No route chosen", "Add a route to see the parcels that carry it.") } }
    }
    func label(_ r: Route, _ e: [Entry]) -> some View {
        Panel("LABEL", "WRITTEN ON THE PARCEL") {
            VStack(alignment: .leading, spacing: 9) {
                Fact("FROM", r.from); Fact("TO", r.to); Fact("PACKED", Text.count(e.count { $0.kind == .packed }, "parcel")); Fact("LAST USED", e.first.map { fullDate($0.date) } ?? "never", e.isEmpty ? .muted : .text); Spacer(minLength: 0)
            }
        }
    }
    func onRoute(_ r: Route, _ e: [Entry]) -> some View {
            Panel("ON THIS ROUTE", "PACKED AND PLACED", inset: false) {
                if e.isEmpty { Empty("No parcels yet", "Parcels packed with this label show here.") { Btn("Pack for this route", .primary) { m.packFor(r) }.padding(.top, 4) } }
                else { let now = m.now(); Rows { ForEach(e) { x in Row(lit: false) { m.entry = x.id; m.go(.history) } _: { Pill(x.tone, x.label).frame(width: 88, alignment: .leading); Text(x.name).font(.ui(13.4)).foregroundStyle(p.tx).lineLimit(1); Spacer(minLength: 6); Note(Text.count(x.files, "file")).fixedSize(); Note(clock(x.date, now), .muted).frame(width: 70, alignment: .trailing) } } } }
            }
    }
}
