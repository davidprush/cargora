// Buttons, pills, fields and the other small parts.
import SwiftUI

/// How a button looks, also used for menus so both match.
struct BtnFace: View {
    enum Kind { case plain, primary, bad }
    @Environment(\.pal) private var p
    @Environment(\.isEnabled) private var on
    let title: String, want: Kind, wide: Bool
    init(_ title: String, _ kind: Kind = .plain, wide: Bool = false) { self.title = title; want = kind; self.wide = wide }
    var body: some View {
        let kind = on ? want : .plain   // a button that cannot be used never looks like the next step
        let edge = switch kind { case .plain: p.bs; case .primary: p.pri; case .bad: p.rd }
        let ink = switch kind { case .plain: p.tx; case .primary: p.pt; case .bad: p.rd }
        Text(title).font(.ui(13, .semibold)).foregroundStyle(ink).lineLimit(1).fixedSize(horizontal: !wide, vertical: true)
            .padding(.horizontal, 12).padding(.vertical, 5.5).frame(maxWidth: wide ? .infinity : nil)
            .background(RoundedRectangle(cornerRadius: 6).fill(kind == .primary ? p.pri : p.btn)).overlay { if !p.mac { RoundedRectangle(cornerRadius: 6).strokeBorder(edge, lineWidth: 1.3) } }
            .contentShape(Rectangle()).opacity(on ? 1 : 0.55)
    }
}
struct Btn: View {
    let title: String, kind: BtnFace.Kind, wide: Bool, action: () -> Void
    init(_ title: String, _ kind: BtnFace.Kind = .plain, wide: Bool = false, action: @escaping () -> Void) { self.title = title; self.kind = kind; self.wide = wide; self.action = action }
    var body: some View { Button(action: action) { BtnFace(title, kind, wide: wide) }.buttonStyle(.plain).accessibilityLabel(title) }
}
struct Pick<C: View>: View { // a button that opens a menu
    let title: String, wide: Bool
    @ViewBuilder var items: C
    init(_ title: String, wide: Bool = false, @ViewBuilder _ items: () -> C) { self.title = title; self.wide = wide; self.items = items() }
    var body: some View { Menu { items } label: { BtnFace(title + " ▾", wide: wide) }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize(horizontal: !wide, vertical: true).accessibilityLabel(title) }
}
struct Pill: View {
    @Environment(\.pal) private var p
    let tone: Tone, text: String
    init(_ tone: Tone, _ text: String) { self.tone = tone; self.text = text }
    var body: some View {
        let c = p.tone(tone)
        Text(text).font(.mono(11.5, .semibold)).foregroundStyle(c).lineLimit(1).fixedSize().padding(.horizontal, 9).padding(.vertical, 3)
            .background(Capsule().fill(c.opacity(p.mac ? 0.14 : 0.11))).overlay { if !p.mac { Capsule().strokeBorder(c.opacity(0.55), lineWidth: 1.3) } }
    }
}
struct Dot: View { @Environment(\.pal) private var p; let tone: Tone; init(_ t: Tone) { tone = t }; var body: some View { Circle().fill(p.mac && tone == .accent ? p.pri : p.tone(tone)).frame(width: 8, height: 8) } }
struct Note: View { // small monospaced text
    @Environment(\.pal) private var p
    let text: String, tone: Tone
    init(_ t: String, _ tone: Tone = .plain) { text = t; self.tone = tone }
    var body: some View { Text(text).font(.mono(12)).foregroundStyle(p.tone(tone)).lineLimit(1) }
}
struct Para: View { // explanatory text
    @Environment(\.pal) private var p
    let text: String
    init(_ t: String) { text = t }
    var body: some View { Text(text).font(.ui(13)).foregroundStyle(p.t2).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading) }
}
struct DotLine: View { // a dot and a sentence that may wrap
    @Environment(\.pal) private var p
    let tone: Tone, text: String
    init(_ tone: Tone, _ text: String) { self.tone = tone; self.text = text }
    var body: some View { HStack(alignment: .firstTextBaseline, spacing: 10) { Dot(tone); Text(text).font(.ui(13.4)).foregroundStyle(p.tx).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0) } }
}
struct Segments: View {
    @Environment(\.pal) private var p
    let items: [String], chosen: Int, pick: (Int) -> Void
    init(_ items: [String], _ chosen: Int, pick: @escaping (Int) -> Void) { self.items = items; self.chosen = chosen; self.pick = pick }
    var body: some View { ViewThatFits(in: .horizontal) { row(11.5, 8); row(11, 5); row(10, 3) } }
    @ViewBuilder func row(_ size: CGFloat, _ pad: CGFloat) -> some View {
        if p.mac {
            HStack(spacing: 2) {
                ForEach(items.indices, id: \.self) { i in
                    Button { pick(i) } label: {
                        Text(items[i].words).font(.ui(size, i == chosen ? .semibold : .regular)).foregroundStyle(i == chosen ? p.tx : p.t2).lineLimit(1).fixedSize().padding(.horizontal, pad).padding(.vertical, 3)
                            .background { if i == chosen { RoundedRectangle(cornerRadius: 6, style: .continuous).fill(p.isLight ? .white : p.bs.opacity(0.7)).shadow(color: .black.opacity(0.18), radius: 1, y: 0.5) } }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(i == chosen ? .isSelected : [])
                }
            }.padding(2).background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.sf.opacity(0.7)))
        } else { boxes(size, pad) }
    }
    func boxes(_ size: CGFloat, _ pad: CGFloat) -> some View {
        HStack(spacing: -1) {
            ForEach(items.indices, id: \.self) { i in
                Button { pick(i) } label: {
                    Text(items[i]).font(.mono(size, .semibold)).foregroundStyle(i == chosen ? p.ac : p.t2).lineLimit(1).fixedSize().padding(.horizontal, pad).padding(.vertical, 4)
                        .background(i == chosen ? p.sel : .clear).overlay(Rectangle().strokeBorder(i == chosen ? p.ac : p.bs, lineWidth: 1)).contentShape(Rectangle())
                }.buttonStyle(.plain).zIndex(i == chosen ? 1 : 0).accessibilityAddTraits(i == chosen ? .isSelected : [])
            }
        }
    }
}
/// A tick box or radio line.
struct Choice: View {
    @Environment(\.pal) private var p
    let text: String, on: Bool, round: Bool, action: () -> Void
    init(_ text: String, _ on: Bool, round: Bool = false, action: @escaping () -> Void) { self.text = text; self.on = on; self.round = round; self.action = action }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                ZStack {
                    if round { Circle().strokeBorder(p.ac, lineWidth: 1.4); if on { Circle().fill(p.ac).padding(3.6) } }
                    else { Rectangle().strokeBorder(p.ac, lineWidth: 1.4); if on { Rectangle().fill(p.ac).padding(3.2) } }
                }.frame(width: 14, height: 14)
                Text(text).font(.ui(13.6, on ? .semibold : .regular)).foregroundStyle(p.tx).lineLimit(1); Spacer(minLength: 0)
            }.frame(height: 26).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(text).accessibilityValue(on ? "on" : "off")
    }
}
struct Field: View {
    @Environment(\.pal) private var p
    let hint: String, icon: Bool
    @Binding var text: String
    var submit: () -> Void
    init(_ hint: String, _ text: Binding<String>, icon: Bool = false, submit: @escaping () -> Void = {}) { self.hint = hint; _text = text; self.icon = icon; self.submit = submit }
    var body: some View {
        HStack(spacing: 7) {
            if icon { Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .semibold)).foregroundStyle(p.t2).accessibilityHidden(true) }
            // macOS fades its own hint to about half strength, so Light and Dark draw it here in full.
            TextField("", text: $text, prompt: !p.mac ? Text(hint).foregroundStyle(p.mu) : nil).textFieldStyle(.plain).font(.mono(12.5)).foregroundStyle(p.tx).onSubmit(submit).accessibilityLabel(hint)
                .overlay(alignment: .leading) { if p.mac, text.isEmpty { Text(hint).font(.mono(12.5)).foregroundStyle(p.mu).lineLimit(1).allowsHitTesting(false).accessibilityHidden(true) } }
            if icon, !text.isEmpty { Button { text = "" } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 12)).foregroundStyle(p.mu) }.buttonStyle(.plain).accessibilityLabel("Clear search") }
        }
        .padding(.horizontal, 10).frame(height: 30).background(RoundedRectangle(cornerRadius: 6).fill(p.mac ? p.sf.opacity(0.7) : p.dim)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(p.mac ? p.bd.opacity(0.6) : p.bs, lineWidth: p.mac ? 0.5 : 1.2))
    }
}
/// Shown inside a card that has nothing to list yet.
struct Empty<C: View>: View {
    @Environment(\.pal) private var p
    let title: String, text: String
    @ViewBuilder var more: C
    init(_ title: String, _ text: String, @ViewBuilder more: () -> C) { self.title = title; self.text = text; self.more = more() }
    var body: some View {
        VStack(spacing: 9) { Text(title).font(.ui(15, .semibold)).foregroundStyle(p.tx); Text(text).font(.ui(13)).foregroundStyle(p.t2).multilineTextAlignment(.center).frame(maxWidth: 420); more }
            .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
extension Empty where C == EmptyView { init(_ title: String, _ text: String) { self.init(title, text) { EmptyView() } } }
/// One line of a list. Lists scroll inside their card.
struct Row<C: View>: View {
    @Environment(\.pal) private var p
    let lit: Bool, action: () -> Void
    @ViewBuilder var content: C
    init(lit: Bool, action: @escaping () -> Void, @ViewBuilder _ content: () -> C) { self.lit = lit; self.action = action; self.content = content() }
    var body: some View {
        HStack(spacing: 10) { content }.padding(.horizontal, 12).frame(height: 38).frame(maxWidth: .infinity, alignment: .leading)
            .background(lit ? p.sel : .clear).overlay(alignment: .leading) { if lit { p.ac.frame(width: 3) } }
            .overlay(alignment: .bottom) { p.bd.opacity(0.55).frame(height: 1) }.contentShape(Rectangle()).onTapGesture(perform: action)
            .accessibilityElement(children: .contain).accessibilityAddTraits(lit ? [.isButton, .isSelected] : .isButton).accessibilityAction(.default, action)
    }
}
struct Rows<C: View>: View { @ViewBuilder var content: C; var body: some View { ScrollView { LazyVStack(spacing: 0) { content } }.frame(maxWidth: .infinity, maxHeight: .infinity) } }
struct Caption: View { let text: String; init(_ t: String) { text = t }; var body: some View { Note(text, .muted) } }
