// The window: title bar, tabs, parcel list, action row, the chosen tab, and the status bar.
import SwiftUI
import CargoraCore

public struct RootView: View {
    @ObservedObject var m: AppModel
    var lights = false   // pictures draw the window buttons that a real window already has
    public init(_ m: AppModel, lights: Bool = false) { self.m = m; self.lights = lights }
    public var body: some View {
        let p = m.palette
        VStack(spacing: 0) {
            TitleBar(m: m, lights: lights)
            Header(m: m)
            HStack(spacing: 0) {
                Sidebar(m: m).frame(width: 262)
                p.bd.frame(width: 1)
                VStack(spacing: 0) {
                    HStack(spacing: 9) { Strip(m: m) }.padding(.horizontal, 13).frame(height: 43)
                    p.bd.frame(height: 1)
                    page.padding(.horizontal, 13).padding(.vertical, 12).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            StatusBar(m: m)
        }
        .background(WindowFill(p: p))
        .overlay { if let b = m.busy, b.shown { BusyView(m: m, b: b) } else if let d = m.dialog { DialogView(m: m, d: d) } }
        .environment(\.pal, p).foregroundStyle(p.tx).tint(p.ac).preferredColorScheme(p.isLight ? .light : .dark)
        .dropDestination(for: URL.self) { u, _ in m.take(u) }
    }
    @ViewBuilder var page: some View {
        switch m.tab {
        case .pack: PackTab(m: m); case .inspect: InspectTab(m: m); case .place: PlaceTab(m: m)
        case .routes: RoutesTab(m: m); case .history: HistoryTab(m: m); case .settings: SettingsTab(m: m)
        }
    }
}
struct TitleBar: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    let lights: Bool
    var body: some View {
        ZStack {
            p.bar
            Text("Cargora").font(.ui(13.5, .semibold)).foregroundStyle(p.t2).backed(p)
            HStack(spacing: 6) {
                if lights { HStack(spacing: 9) { ForEach([0xff5f57, 0xfebc2e, 0x28c840], id: \.self) { c in Circle().fill(Color(red: Double(c >> 16) / 255, green: Double(c >> 8 & 255) / 255, blue: Double(c & 255) / 255)).frame(width: 12, height: 12) } }.padding(.leading, 16) }
                Spacer()
            }.padding(.trailing, 12)
        }.frame(height: 33).overlay(alignment: .bottom) { p.bd.frame(height: 1).offset(y: 1) }.padding(.bottom, 1)
    }
}
struct Logo: View { // a crate with a tick on it
    @Environment(\.pal) private var p
    var body: some View {
        Canvas { c, s in
            c.scaleBy(x: s.width / 40, y: s.height / 40)
            let r = Path(roundedRect: CGRect(x: 1, y: 1, width: 38, height: 38), cornerRadius: 9)
            c.fill(r, with: .color(p.sf)); c.stroke(r, with: .color(p.bs))
            func line(_ a: [(Double, Double)], _ k: Color) { var q = Path(); q.addLines(a.map { CGPoint(x: $0.0, y: $0.1) }); c.stroke(q, with: .color(k), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)) }
            line([(20, 7), (32, 13), (32, 27), (20, 33), (8, 27), (8, 13), (20, 7)], p.ac); line([(8, 13), (20, 19), (32, 13)], p.ac)
            line([(14, 24.5), (18.5, 28), (27, 19.5)], p.am)
        }.frame(width: 40, height: 40).accessibilityHidden(true)
    }
}
struct Header: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    var body: some View {
        HStack(spacing: 11) {
            Logo()
            VStack(alignment: .leading, spacing: 0) { Text("Cargora").font(.ui(22, .bold)).kerning(-0.4); Note("Parcel desk").backed(p, 4, 1) }.fixedSize().frame(width: 118, alignment: .leading)
            HStack(spacing: 14) {
                ForEach(Tab.allCases, id: \.self) { t in
                    Button { m.go(t) } label: {
                        Text(t.label).font(.mono(12.5, .semibold)).foregroundStyle(m.tab == t ? p.ac : p.t2).fixedSize().padding(.horizontal, 10).padding(.vertical, 8)
                            .overlay(alignment: .bottom) { if m.tab == t { p.ac.frame(height: 3) } }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(m.tab == t ? [.isSelected] : [])
                }
            }.backed(p, 4, 0).frame(maxWidth: .infinity)
            Button { m.go(.inspect) } label: {
                VStack(alignment: .trailing, spacing: 1) { Text("OPEN PARCEL").font(.mono(11.5, .semibold)).foregroundStyle(p.mu); HStack(spacing: 5) { Dot(m.inspection == nil ? .muted : m.inspection!.passed ? .good : .bad); Text(state).font(.ui(13, .bold)) } }.backed(p).contentShape(Rectangle())
            }.buttonStyle(.plain).frame(width: 118, alignment: .trailing).help("Go to the open parcel").accessibilityLabel("Open parcel").accessibilityValue(state)
        }.padding(.horizontal, 16).frame(height: 59).overlay(alignment: .bottom) { p.bd.frame(height: 1).offset(y: 1) }.padding(.bottom, 1)
    }
}
extension Header { var state: String { m.inspection == nil ? "None" : m.inspection!.passed ? "Passed" : "Did not pass" } }
/// Shown over the window while a long job runs.
struct BusyView: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    let b: Busy
    var body: some View {
        ZStack {
            Color.black.opacity(0.55).contentShape(Rectangle()).onTapGesture {}
            VStack(alignment: .leading, spacing: 13) {
                Text(b.title).font(.ui(16, .bold)).foregroundStyle(p.tx)
                GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(p.dim); Capsule().fill(p.ac).frame(width: max(8, g.size.width * b.fraction)) } }.frame(height: 8).accessibilityLabel("Progress").accessibilityValue("\(Int(b.fraction * 100)) percent")
                HStack { Note("\(Int(b.fraction * 100))%"); Spacer(); Btn("Stop") { m.stop() }.keyboardShortcut(.cancelAction) }
            }.padding(18).frame(width: 440).background(p.sheet).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(p.bs, lineWidth: 1)).overlay(Corners().fill(p.mark).allowsHitTesting(false)).accessibilityAddTraits(.isModal)
        }
    }
}
struct StatusBar: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    var body: some View {
        HStack(spacing: 16) {
            item("PARCELS", "\(m.parcels.count)"); item("HISTORY", "\(m.history.entries.count)"); item("ROUTES", "\(m.routes.routes.count)")
            item("KEPT IN", m.settings.parcels == nil ? "own folder" : "your folder"); item("NETWORK", "not used", p.gn); item("CHECKSUM", "SHA-256")
            Spacer(minLength: 8)
            if let s = m.store.problem { Text(s).font(.mono(12)).foregroundStyle(p.rd).lineLimit(1).backed(p) } else if let s = m.said { Text(s).font(.mono(12)).foregroundStyle(p.gn).lineLimit(1).backed(p).layoutPriority(-1) }
        }.padding(.horizontal, 13).frame(height: 27).background(p.bar).overlay(alignment: .top) { p.bd.frame(height: 1) }
    }
    func item(_ a: String, _ b: String, _ c: Color? = nil) -> some View { HStack(spacing: 5) { Text(a).font(.mono(11.5, .bold)).foregroundStyle(c ?? p.ac); Text(b).font(.mono(12)).foregroundStyle(p.t2).lineLimit(1) }.fixedSize().backed(p) }
}
struct DialogView: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    let d: Dialog
    var body: some View {
        ZStack {
            Color.black.opacity(0.55).contentShape(Rectangle()).onTapGesture {}
            VStack(alignment: .leading, spacing: 13) {
                Text(d.title).font(.ui(16, .bold)).foregroundStyle(p.tx).fixedSize(horizontal: false, vertical: true)
                Para(d.text)
                HStack(spacing: 9) {
                    Spacer()
                    if d.action != nil { Btn("Cancel") { m.dialog = nil }.keyboardShortcut(.cancelAction) }
                    // Return never confirms something that cannot be taken back.
                    if d.bad { Btn(d.ok, .bad, action: done) } else { Btn(d.ok, .primary, action: done).keyboardShortcut(.defaultAction) }
                }
            }
            .padding(18).frame(width: 440).background(p.sheet).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(p.bs, lineWidth: 1)).overlay(Corners().fill(p.mark).allowsHitTesting(false))
            .accessibilityAddTraits(.isModal)
        }
    }
    func done() { m.dialog = nil; d.action?() }
}
