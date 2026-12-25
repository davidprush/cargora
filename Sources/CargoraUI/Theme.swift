// The themes. Every colour in the window comes from here.
import SwiftUI
import AppKit

/// What can be chosen in Settings, under Appearance. System follows macOS.
public enum Theme: String, CaseIterable, Sendable {
    case system, light, dark, huddy, slate = "huddy-slate"
    init(saved id: String) { self = Theme(rawValue: id) ?? .system }
    var name: String { switch self { case .system: "System"; case .light: "Light"; case .dark: "Dark"; case .huddy: "HUDdy"; case .slate: "HUDdy Slate" } }
    func palette(systemDark: Bool) -> Palette { switch self { case .system: systemDark ? .dark : .light; case .light: .light; case .dark: .dark; case .huddy: .huddy; case .slate: .slate } }
    /// Light and Dark also apply to open panels and menus. The other themes leave those to macOS.
    var appearance: NSAppearance? { switch self { case .light: NSAppearance(named: .aqua); case .dark: NSAppearance(named: .darkAqua); default: nil } }
}

public struct Palette: Equatable, Sendable {
    public let id: String, name: String
    /// How strongly the window colour covers the blur. Nil for the painted themes, which have no blur.
    let glass: Double?
    let bg, win, bar, sf, card, dim, bd, bs, tx, t2, mu, ac, gn, am, rd, pu, cy, pri, pt, sel: Color
    /// A solid card for dialogs, and the colour of the card corner marks.
    let sheet, mark: Color
    /// Goes behind small text that sits straight on the blur, so it stays readable over any desktop. Clear in the painted themes.
    let back: Color
    var isLight: Bool { id == "light" }
    init(_ id: String, _ name: String, glass: Double? = nil, _ h: [UInt32]) {
        self.id = id; self.name = name; self.glass = glass
        let c = h.map { Color(.sRGB, red: Double($0 >> 16) / 255, green: Double($0 >> 8 & 255) / 255, blue: Double($0 & 255) / 255) }
        bg = c[0]; win = c[1]; bar = glass == nil ? c[2] : .clear; sf = c[3]; sheet = c[4]; card = glass == nil ? c[4] : c[4].opacity(0.55); mark = glass == nil ? c[11] : c[7]; back = glass == nil ? .clear : c[1].opacity(0.6); dim = c[5]; bd = c[6]; bs = c[7]; tx = c[8]; t2 = c[9]; mu = c[10]; ac = c[11]; gn = c[12]; am = c[13]; rd = c[14]; pu = c[15]; cy = c[16]; pri = c[17]; pt = c[18]; sel = c[19]
    }
    public static let huddy = Palette("huddy", "HUDdy", [0x04080f, 0x070d16, 0x0a1420, 0x0b1523, 0x0f1c2e, 0x0b1422, 0x1e3a5f, 0x2d5a8e, 0xebf5ff, 0x9dc0e0, 0x7fa3c7, 0x38bdf8, 0x34d399, 0xfbbf24, 0xfb7185, 0xc084fc, 0x22d3ee, 0x38bdf8, 0x04121f, 0x0d2c44])
    public static let slate = Palette("huddy-slate", "HUDdy Slate", [0x080b10, 0x0d1117, 0x11161e, 0x11161e, 0x161b22, 0x12161d, 0x30363d, 0x484f58, 0xe6edf3, 0xa9b3bf, 0x8d96a1, 0x4493f8, 0x3fb950, 0xd29922, 0xf85149, 0xbc8cff, 0x56d4dd, 0x2a74d8, 0xffffff, 0x152a45])
    static let light = Palette("light", "Light", glass: 0.42, [0xf5f5f7, 0xf5f5f7, 0xf5f5f7, 0xffffff, 0xffffff, 0xf0f0f3, 0xd2d2d7, 0xa9a9b0, 0x1d1d1f, 0x38383b, 0x454549, 0x004a9e, 0x0f5423, 0x683e00, 0x98000f, 0x652c82, 0x004f73, 0x007aff, 0xffffff, 0xd9e9ff])
    static let dark = Palette("dark", "Dark", glass: 0.45, [0x1e1e1e, 0x1e1e1e, 0x1e1e1e, 0x3a3a3d, 0x2a2a2c, 0x323234, 0x4a4a4e, 0x6a6a70, 0xf5f5f7, 0xd6d6db, 0xc8c8cd, 0x8ec7ff, 0x4fdc78, 0xffd60a, 0xffa099, 0xe2b4fb, 0x7fdcff, 0x0a84ff, 0xffffff, 0x0a3a6b])
    func tone(_ t: Tone) -> Color { switch t { case .accent: ac; case .good: gn; case .warn: am; case .plum: pu; case .cyan: cy; case .bad: rd; case .plain: t2; case .muted: mu; case .text: tx } }
}
enum Tone: Sendable { case accent, good, warn, plum, cyan, bad, plain, muted, text }

/// The blur behind the window in Light and Dark. Always active, so it looks the same when another window is in front.
struct Backdrop: NSViewRepresentable {
    static func make() -> NSVisualEffectView { let v = NSVisualEffectView(); v.material = .hudWindow; v.blendingMode = .behindWindow; v.state = .active; return v }
    func makeNSView(context: Context) -> NSVisualEffectView { Self.make() }
    func updateNSView(_ v: NSVisualEffectView, context: Context) {}
}
/// Lets the desktop show through the window only while a theme with blur is used.
struct WindowGlass: NSViewRepresentable {
    let on: Bool
    final class Probe: NSView {
        var on = false { didSet { tune() } }
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); tune() }
        func tune() { DispatchQueue.main.async { [weak self] in guard let self, let w = window else { return }; w.isOpaque = !on; w.backgroundColor = on ? .clear : .windowBackgroundColor } }
    }
    func makeNSView(context: Context) -> Probe { let v = Probe(); v.on = on; return v }
    func updateNSView(_ v: Probe, context: Context) { if v.on != on { v.on = on } }
}
struct WindowFill: View {
    let p: Palette
    var body: some View { ZStack { if let g = p.glass { Backdrop(); p.win.opacity(g) } else { p.win }; WindowGlass(on: p.glass != nil).frame(width: 0, height: 0) }.ignoresSafeArea() }
}

extension View {
    /// Puts the backing for small text a little outside this view, without moving anything.
    func backed(_ p: Palette, _ x: CGFloat = 5, _ y: CGFloat = 2) -> some View { background { RoundedRectangle(cornerRadius: 5).fill(p.back).padding(.horizontal, -x).padding(.vertical, -y) } }
}

private struct PaletteKey: EnvironmentKey { static let defaultValue = Palette.huddy }
extension EnvironmentValues { var pal: Palette { get { self[PaletteKey.self] } set { self[PaletteKey.self] = newValue } } }

extension Font {
    static func ui(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .system(size: s, weight: w) }
    static func mono(_ s: CGFloat, _ w: Font.Weight = .medium) -> Font { .system(size: s, weight: w, design: .monospaced) }
}
