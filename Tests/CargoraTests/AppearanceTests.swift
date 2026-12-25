// The themes: System follows macOS, and Light and Dark blur what is behind the window.
import XCTest
import SwiftUI
@testable import CargoraCore
@testable import CargoraUI

@MainActor final class AppearanceTests: ModelCase {
    func looks(_ a: NSAppearance.Name) { NSApplication.shared.appearance = NSAppearance(named: a) }
    func testSystemIsTheDefaultAndEveryThemeCanBeChosen() {
        XCTAssertEqual(Preferences().theme, "system"); let m = model(); XCTAssertEqual(m.theme, .system); XCTAssertEqual(Theme.allCases.map(\.name), ["System", "Light", "Dark", "HUDdy", "HUDdy Slate"]); XCTAssertEqual(Theme(saved: "unknown"), .system)
        for (t, p) in [(Theme.light, Palette.light), (.dark, .dark), (.huddy, .huddy), (.slate, .slate)] { for d in [true, false] { XCTAssertEqual(t.palette(systemDark: d), p) } }
        XCTAssertEqual(Theme.system.palette(systemDark: true), .dark); XCTAssertEqual(Theme.system.palette(systemDark: false), .light)
        defer { NSApplication.shared.appearance = nil }; for t in Theme.allCases { m.setTheme(t); m.finish(); XCTAssertEqual(model().theme, t) }
    }
    func testAnOlderSavedChoiceIsKept() throws {
        try write(data, "settings.json", #"{"theme":"huddy-slate"}"#); XCTAssertEqual(model().palette, .slate); try write(data, "settings.json", #"{"theme":"huddy"}"#); XCTAssertEqual(model().palette, .huddy); try write(data, "settings.json", "{}"); XCTAssertEqual(model().theme, .system)
    }
    func testSystemFollowsMacOSWhileTheAppIsOpen() async throws {
        let m = model(); defer { NSApplication.shared.appearance = nil }; m.followAppearance()
        looks(.aqua); try await until("light") { m.palette == .light }; looks(.darkAqua); try await until("dark") { m.palette == .dark }; looks(.aqua); try await until("light again") { m.palette == .light }
        for t in [Theme.huddy, .slate, .dark] { m.setTheme(t); looks(.darkAqua); looks(.aqua); XCTAssertEqual(m.palette.id, t.rawValue) }
        m.setTheme(.light); XCTAssertEqual(NSApplication.shared.appearance?.name, .aqua); m.setTheme(.dark); XCTAssertEqual(NSApplication.shared.appearance?.name, .darkAqua)
        m.setTheme(.system); XCTAssertNil(NSApplication.shared.appearance); let dark = NSApplication.shared.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua; XCTAssertEqual(m.palette, dark ? .dark : .light)
    }
    func testBlurStaysActiveBehindTheWindow() {
        let v = Backdrop.make(); XCTAssertEqual(v.material, .hudWindow); XCTAssertEqual(v.blendingMode, .behindWindow); XCTAssertEqual(v.state, .active)
        XCTAssertEqual(Palette.light.glass, 0.42); XCTAssertEqual(Palette.dark.glass, 0.45)
    }
    func testTheWindowLetsTheBlurThroughOnlyInLightAndDark() async throws {
        func blurs(_ v: NSView) -> [NSVisualEffectView] { (v as? NSVisualEffectView).map { [$0] } ?? v.subviews.flatMap(blurs) }
        let m = model(); defer { NSApplication.shared.appearance = nil }; m.setTheme(.huddy)
        let w = NSWindow(contentRect: CGRect(x: -9000, y: -9000, width: 1200, height: 700), styleMask: [.titled], backing: .buffered, defer: false); w.isReleasedWhenClosed = false; let v = NSHostingView(rootView: RootView(m)); w.contentView = v
        for (t, glass) in [(Theme.huddy, false), (.dark, true), (.slate, false), (.light, true), (.huddy, false)] {
            m.setTheme(t); try await until("\(t) window") { v.layoutSubtreeIfNeeded(); return w.isOpaque == !glass && blurs(v).filter { $0.material == .hudWindow }.count == (glass ? 1 : 0) }
            XCTAssertEqual(w.backgroundColor, glass ? .clear : .windowBackgroundColor); if glass { let b = blurs(v).first { $0.material == .hudWindow }; XCTAssertEqual(b?.state, .active); XCTAssertEqual(b?.blendingMode, .behindWindow) }
        }
        w.contentView = nil; w.close()
    }
    typealias RGB = [Double]
    func rgb(_ c: Color) -> RGB { let n = NSColor(c).usingColorSpace(.sRGB)!; return [n.redComponent, n.greenComponent, n.blueComponent].map { Double($0) } }
    func rgb(_ h: Int) -> RGB { [h >> 16, h >> 8 & 255, h & 255].map { Double($0) / 255 } }
    func over(_ top: Color, _ below: RGB) -> RGB { let a = Double(NSColor(top).alphaComponent); return zip(rgb(top), below).map { $0 * a + $1 * (1 - a) } }
    func ratio(_ a: RGB, _ b: RGB) -> Double {
        func light(_ c: RGB) -> Double { let f = c.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }; return 0.2126 * f[0] + 0.7152 * f[1] + 0.0722 * f[2] }
        return (max(light(a), light(b)) + 0.05) / (min(light(a), light(b)) + 0.05)
    }
    func inks(_ p: Palette) -> [(String, Color)] { [("t2", p.t2), ("mu", p.mu), ("ac", p.ac), ("gn", p.gn), ("am", p.am), ("rd", p.rd), ("pu", p.pu), ("cy", p.cy)] }
    func testTextIsReadableInLightAndDark() {
        for p in [Palette.light, .dark] { for (n, ink) in inks(p) + [("tx", p.tx)] { for (g, ground) in [("win", p.win), ("sheet", p.sheet), ("dim", p.dim), ("sel", p.sel), ("sf", p.sf)] { XCTAssertGreaterThanOrEqual(ratio(rgb(ink), rgb(ground)), 4.5, "\(p.name) \(n) on \(g)") } } }
    }
    /// The window colour as measured on screen, blur and tint included, over desktops of one flat colour: white, black, grey, red, green, blue, yellow and magenta.
    static let glass: [(Palette, [Int])] = [
        (.dark, [0x666666, 0x1a1a1a, 0x3a3b3a, 0x661a1a, 0x1a661a, 0x1a1b66, 0x66661a, 0x661a66]),
        (.light, [0xeeefef, 0xa9a9aa, 0xcbcbcb, 0xeea9aa, 0xa9efaa, 0xa9aeef, 0xeeefaa, 0xeea9ef])]
    func testSmallTextStaysReadableOverAnyDesktop() {
        for (p, grounds) in Self.glass { for g in grounds.map(rgb) { for (n, ink) in inks(p) {
            for (place, under) in [("backing", over(p.back, g)), ("card", over(p.card, g))] {
                XCTAssertGreaterThanOrEqual(ratio(rgb(ink), under), 4.5, "\(p.name) \(n) on the \(place) over \(g)")
                XCTAssertGreaterThanOrEqual(ratio(rgb(ink), over(ink.opacity(0.11), over(p.back, under))), 4.5, "\(p.name) \(n) pill on the \(place) over \(g)")
            }
            XCTAssertGreaterThanOrEqual(ratio(rgb(p.tx), g), 4.5, "\(p.name) main text straight on the blur over \(g)")
        } } }
    }
    func testPaintedThemesHaveNoBackingAndKeepTheirColours() {
        for p in [Palette.huddy, .slate] { XCTAssertEqual(p.back, .clear); XCTAssertNil(p.glass) }
        for (p, want) in [(Palette.huddy, [0x9dc0e0, 0x7fa3c7, 0x38bdf8, 0x34d399, 0xfbbf24, 0xfb7185, 0xc084fc, 0x22d3ee]), (.slate, [0xa9b3bf, 0x8d96a1, 0x4493f8, 0x3fb950, 0xd29922, 0xf85149, 0xbc8cff, 0x56d4dd])] { for ((n, c), h) in zip(inks(p), want) { XCTAssertEqual(c, Color(.sRGB, red: Double(h >> 16) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255), "\(p.name) \(n)") } }
    }
}
