// A stack whose children share the space by weight, so the cards always fill the window.
import SwiftUI

private struct Share: LayoutValueKey { static let defaultValue: CGFloat = 1 }
extension View {
    /// A share of the free space.
    func flex(_ w: CGFloat) -> some View { layoutValue(key: Share.self, value: w) }
    /// An exact size along the stack.
    func fixed(_ s: CGFloat) -> some View { layoutValue(key: Share.self, value: -s) }
}
struct Flex: Layout {
    #if DEBUG
    /// Cards that need more room than they were given. The window tests require this to stay empty.
    nonisolated(unsafe) static var tooWide: [String] = []
    #endif
    var axis: Axis = .vertical, spacing: CGFloat = 12
    static func across<C: View>(spacing: CGFloat = 12, @ViewBuilder _ content: () -> C) -> some View { Flex(axis: .horizontal, spacing: spacing)(content) }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions(by: CGSize(width: 400, height: 300)) }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let v = axis == .vertical, w = subviews.map { $0[Share.self] }, full = (v ? b.height : b.width) - spacing * CGFloat(max(0, subviews.count - 1))
        let free = max(0, full + w.filter { $0 < 0 }.reduce(0, +)), sum = max(0.001, w.filter { $0 > 0 }.reduce(0, +))
        var at = v ? b.minY : b.minX
        for (i, s) in subviews.enumerated() {
            let n = w[i] < 0 ? -w[i] : free * w[i] / sum
            #if DEBUG
            let room = v ? b.width : n, need = s.sizeThatFits(ProposedViewSize(width: room, height: v ? n : b.height)).width
            if room > 1, need > room + 1 { Flex.tooWide.append("card \(i) of \(axis) needs \(Int(need)), has \(Int(room))") }
            let tall = s.sizeThatFits(ProposedViewSize(width: room, height: v ? n : b.height)).height, high = v ? n : b.height
            if high > 1, tall > high + 1 { Flex.tooWide.append("card \(i) of \(axis) needs height \(Int(tall)), has \(Int(high))") }
            #endif
            s.place(at: v ? CGPoint(x: b.minX, y: at) : CGPoint(x: at, y: b.minY), proposal: v ? ProposedViewSize(width: b.width, height: n) : ProposedViewSize(width: n, height: b.height))
            at += n + spacing
        }
    }
}
/// Wraps small items onto as many lines as they need.
struct Wrap: Layout {
    var gap: CGFloat = 8
    private func lines(_ w: CGFloat, _ s: Subviews) -> ([CGPoint], CGSize) {
        var p: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, h: CGFloat = 0, most: CGFloat = 0
        for v in s { let z = v.sizeThatFits(.unspecified); if x > 0, x + z.width > w { x = 0; y += h + gap; h = 0 }; p.append(CGPoint(x: x, y: y)); x += z.width + gap; h = max(h, z.height); most = max(most, x - gap) }
        return (p, CGSize(width: most, height: y + h))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { lines(proposal.width ?? 300, subviews).1 }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { for (i, p) in lines(b.width, subviews).0.enumerated() { subviews[i].place(at: CGPoint(x: b.minX + p.x, y: b.minY + p.y), proposal: .unspecified) } }
}
/// Holds one text that must never be cut. The window tests read which texts are on screen, and whether each had its full width.
struct Whole: Layout {
    let name: String
    #if DEBUG
    nonisolated(unsafe) static var drawn: [String: Bool] = [:], shown: Set<String> = []
    #endif
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { subviews[0].sizeThatFits(proposal) }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        #if DEBUG
        Whole.drawn[name] = (Whole.drawn[name] ?? true) && b.width + 0.5 >= subviews[0].sizeThatFits(.unspecified).width
        #endif
        subviews[0].place(at: b.origin, proposal: ProposedViewSize(b.size))
    }
}
extension View {
    /// Of several versions of a text, only the one that is used appears.
    func whole(_ name: String) -> some View {
        #if DEBUG
        Whole(name: name) { self }.onAppear { Whole.shown.insert(name) }
        #else
        self
        #endif
    }
}
