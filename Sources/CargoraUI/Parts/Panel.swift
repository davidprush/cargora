// The card every tab is built from, with the HUD corner marks.
import SwiftUI

struct Corners: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        for (x, sx) in [(r.minX, 1.0), (r.maxX, -1.0)] { for (y, sy) in [(r.minY, 1.0), (r.maxY, -1.0)] {
            p.addRect(CGRect(x: min(x, x + 14 * sx), y: min(y, y + 2 * sy), width: 14, height: 2))
            p.addRect(CGRect(x: min(x, x + 2 * sx), y: min(y, y + 14 * sy), width: 2, height: 14))
        } }
        return p
    }
}
extension View {
    /// The HUD corner marks, only in HUDdy and HUDdy Slate.
    func hud(_ p: Palette) -> some View { overlay { if !p.mac { Corners().fill(p.ac).allowsHitTesting(false) } } }
    /// The frame of a dialog.
    @ViewBuilder func sheet(_ p: Palette) -> some View {
        if p.mac { background(p.sheet).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(p.bs, lineWidth: 0.5)).shadow(color: .black.opacity(0.3), radius: 24, y: 8) }
        else { background(p.sheet).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(p.bs, lineWidth: 1)).hud(p) }
    }
}
/// The mark before a card's title.
struct Lead: View { @Environment(\.pal) private var p; var body: some View { Group { if p.mac { Circle().fill(p.pri) } else { Rectangle().fill(p.cy) } }.frame(width: 7, height: 7) } }
struct Panel<Extra: View, Content: View>: View {
    @Environment(\.pal) private var p
    let title: String, note: String, brief: String
    var chosen = false, inset = true
    @ViewBuilder var extra: Extra
    @ViewBuilder var content: Content
    /// `brief` stands in for the note when there is no room for all of it. If that does not fit either, neither is drawn.
    init(_ title: String, _ note: String = "", brief: String = "", chosen: Bool = false, inset: Bool = true, @ViewBuilder extra: () -> Extra, @ViewBuilder content: () -> Content) {
        self.title = title; self.note = note; self.brief = brief; self.chosen = chosen; self.inset = inset; self.extra = extra(); self.content = content()
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Lead()
                Text(title).font(.mono(13, .semibold)).foregroundStyle(p.tx).lineLimit(1).layoutPriority(2)
                if brief.isEmpty { Text(note).font(.mono(12)).foregroundStyle(p.t2).lineLimit(1) }
                else { ViewThatFits(in: .horizontal) { ForEach([note, brief], id: \.self) { Text($0).font(.mono(12)).foregroundStyle(p.t2).fixedSize().accessibilityLabel(note) }; Color.clear.frame(width: 0, height: 0) } }
                Spacer(minLength: 0)
                extra.layoutPriority(1)
            }
            .padding(.horizontal, 12).frame(height: 35)
            p.hair.frame(height: p.hairline)
            content.padding(.horizontal, inset ? 12 : 0).padding(.vertical, inset ? 9 : 0).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).clipped()
        }
        .background(p.card)
        .overlay(RoundedRectangle(cornerRadius: p.round, style: .continuous).strokeBorder(chosen ? p.ac : p.hair, lineWidth: chosen ? 1 : p.hairline))
        .clipShape(RoundedRectangle(cornerRadius: p.round, style: .continuous))
        .hud(p)
        .accessibilityElement(children: .contain).accessibilityLabel(title)
    }
}
extension Panel where Extra == EmptyView {
    init(_ title: String, _ note: String = "", chosen: Bool = false, inset: Bool = true, @ViewBuilder content: () -> Content) { self.init(title, note, chosen: chosen, inset: inset, extra: { EmptyView() }, content: content) }
}
