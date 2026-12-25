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
    /// A solid card for dialogs.
    let sheet: Color
    /// Light and Dark look like a macOS app, with rounded cards and the system font. HUDdy and HUDdy Slate keep the HUD look.
    var mac: Bool { glass != nil }
    /// The corner of a card, and the line around it.
    var round: CGFloat { mac ? 10 : 4 }
    var hair: Color { mac ? bd.opacity(0.7) : bd }
    /// An ordinary button, in Light and Dark.
    var btn: Color { mac ? sf.opacity(0.75) : sf }
    var hairline: CGFloat { mac ? 0.5 : 1 }
    var isLight: Bool { id == "light" }
    init(_ id: String, _ name: String, glass: Double? = nil, _ h: [UInt32]) {
        self.id = id; self.name = name; self.glass = glass
        let c = h.map { Color(.sRGB, red: Double($0 >> 16) / 255, green: Double($0 >> 8 & 255) / 255, blue: Double($0 & 255) / 255) }
        bg = c[0]; win = c[1]; bar = glass == nil ? c[2] : .clear; sf = c[3]; sheet = c[4]; card = glass == nil ? c[4] : c[4].opacity(id == "light" ? 0.6 : 0.5); dim = c[5]; bd = c[6]; bs = c[7]; tx = c[8]; t2 = c[9]; mu = c[10]; ac = c[11]; gn = c[12]; am = c[13]; rd = c[14]; pu = c[15]; cy = c[16]; pri = c[17]; pt = c[18]; sel = c[19]
    }
    public static let huddy = Palette("huddy", "HUDdy", [0x04080f, 0x070d16, 0x0a1420, 0x0b1523, 0x0f1c2e, 0x0b1422, 0x1e3a5f, 0x2d5a8e, 0xebf5ff, 0x9dc0e0, 0x7fa3c7, 0x38bdf8, 0x34d399, 0xfbbf24, 0xfb7185, 0xc084fc, 0x22d3ee, 0x38bdf8, 0x04121f, 0x0d2c44])
    public static let slate = Palette("huddy-slate", "HUDdy Slate", [0x080b10, 0x0d1117, 0x11161e, 0x11161e, 0x161b22, 0x12161d, 0x30363d, 0x484f58, 0xe6edf3, 0xa9b3bf, 0x8d96a1, 0x4493f8, 0x3fb950, 0xd29922, 0xf85149, 0xbc8cff, 0x56d4dd, 0x2a74d8, 0xffffff, 0x152a45])
    /// Every surface, line and accent colour, and how much of the blur each lets through, is Nestora's. Small coloured and grey text is a shade stronger, so it stays readable with nothing behind it.
    static let light = Palette("light", "Light", glass: 0.42, [0xf5f5f7, 0xf5f5f7, 0xf5f5f7, 0xf0f0f3, 0xffffff, 0xf2f2f5, 0xdcdce0, 0xc7c7cc, 0x1d1d1f, 0x515154, 0x5e5e63, 0x005cc0, 0x1b7032, 0x8f5000, 0xc00013, 0x8040a2, 0x00648f, 0x007aff, 0xffffff, 0xd9e9ff])
    static let dark = Palette("dark", "Dark", glass: 0.45, [0x1e1e1e, 0x1e1e1e, 0x1e1e1e, 0x323234, 0x2a2a2c, 0x242426, 0x3d3d40, 0x545458, 0xf5f5f7, 0xb8b8bd, 0xa4a4a9, 0x52a6ff, 0x30d158, 0xffd60a, 0xff7f78, 0xd484fa, 0x64d2ff, 0x0a84ff, 0xffffff, 0x0a3a6b])
    func tone(_ t: Tone) -> Color { switch t { case .accent: ac; case .good: gn; case .warn: am; case .plum: pu; case .cyan: cy; case .bad: rd; case .plain: t2; case .muted: mu; case .text: tx } }
}
enum Tone: Sendable { case accent, good, warn, plum, cyan, bad, plain, muted, text }

/// The blur behind the window in Light and Dark. Always active, so it looks the same when another window is in front.
struct Backdrop: NSViewRepresentable {
    static func make() -> NSVisualEffectView { let v = NSVisualEffectView(); v.material = .hudWindow; v.blendingMode = .behindWindow; v.state = .active; return v }
    func makeNSView(context: Context) -> NSVisualEffectView { Self.make() }
    func updateNSView(_ v: NSVisualEffectView, context: Context) {}
}
/// Nestora's window: the blurred desktop with a thin coat of the window colour over it.
struct WindowFill: View {
    let p: Palette
    var body: some View { ZStack { if let g = p.glass { Backdrop(); p.win.opacity(g) } else { p.win } }.ignoresSafeArea().background { WindowGlass(clear: p.mac, solid: p.win) } }
}
/// Lets the desktop show through the window only in Light and Dark.
struct WindowGlass: NSViewRepresentable {
    let clear: Bool, solid: Color
    func makeNSView(context: Context) -> NSView { let v = NSView(); DispatchQueue.main.async { tune(v) }; return v }
    func updateNSView(_ v: NSView, context: Context) { DispatchQueue.main.async { tune(v) } }
    func tune(_ v: NSView) { guard let w = v.window else { return }; w.isOpaque = !clear; w.backgroundColor = clear ? .clear : NSColor(solid) }
}

private struct PaletteKey: EnvironmentKey { static let defaultValue = Palette.huddy }
extension EnvironmentValues { var pal: Palette { get { self[PaletteKey.self] } set { self[PaletteKey.self] = newValue } } }

extension Font {
    static func ui(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .system(size: s, weight: w) }
    /// Monospaced in HUDdy and HUDdy Slate, the system font in Light and Dark.
    static func mono(_ s: CGFloat, _ w: Font.Weight = .medium) -> Font { MainActor.assumeIsolated { Look.mac } ? .system(size: s, weight: w) : code(s, w) }
    /// Always monospaced, for checksums that are compared by eye.
    static func code(_ s: CGFloat, _ w: Font.Weight = .medium) -> Font { .system(size: s, weight: w, design: .monospaced) }
}
/// Which look is being drawn. The window sets it before anything else is drawn.
@MainActor enum Look { static var mac = false }
extension String {
    /// Labels such as PROBLEMS 2 read as words, Problems 2, in Light and Dark.
    var words: String { prefix(1) + dropFirst().lowercased() }
}
