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
    func testTheDesktopShowsThroughTheWindowOnlyInLightAndDark() async throws {
        func blurs(_ v: NSView) -> [NSVisualEffectView] { (v as? NSVisualEffectView).map { [$0] } ?? v.subviews.flatMap(blurs) }
        let m = model(); defer { NSApplication.shared.appearance = nil }; m.setTheme(.huddy)
        let w = NSWindow(contentRect: CGRect(x: -9000, y: -9000, width: 1200, height: 700), styleMask: [.titled], backing: .buffered, defer: false); w.isReleasedWhenClosed = false; let v = NSHostingView(rootView: RootView(m)); w.contentView = v
        for (t, glass) in [(Theme.huddy, false), (.dark, true), (.slate, false), (.light, true), (.huddy, false)] {
            m.setTheme(t); try await until("\(t) window") { v.layoutSubtreeIfNeeded(); return w.isOpaque == !glass && w.backgroundColor == (glass ? .clear : NSColor(m.palette.win)) && blurs(v).filter { $0.material == .hudWindow }.count == (glass ? 1 : 0) }
            XCTAssertEqual(Look.mac, glass); if glass { let b = blurs(v).first { $0.material == .hudWindow }; XCTAssertEqual(b?.state, .active); XCTAssertEqual(b?.blendingMode, .behindWindow) }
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
    func testTextIsReadableStraightOnTheBlur() {
        for (p, grounds) in Self.glass { for (i, g) in grounds.map(rgb).enumerated() { for (place, under) in [("window", g), ("sidebar", over(p.dim.opacity(0.35), g)), ("card", over(p.card, g))] {
            XCTAssertGreaterThanOrEqual(ratio(rgb(p.tx), under), 4.5, "\(p.name) main text on the \(place) over \(g)"); XCTAssertGreaterThanOrEqual(ratio(rgb(p.tx), over(p.btn, under)), 4.5, "\(p.name) button on the \(place) over \(g)")
            // Small coloured and grey text: full contrast over a desktop as dark or light as the theme, and enough over mid grey. A clashing desktop lowers it, as in Nestora.
            let least = i == (p.isLight ? 0 : 1) ? 4.5 : i == 2 ? 3 : 0; for (n, ink) in inks(p) { XCTAssertGreaterThanOrEqual(ratio(rgb(ink), under), least, "\(p.name) \(n) on the \(place) over \(g)") }
        } } }
    }
    /// Nestora 89e7725, value for value: window tint, sidebar, card, field and button fills, lines, and the main blue.
    func testSurfacesAreNestorasOwn() {
        for (p, veil, card, win, sf, face, dim, bd, bs, pri, sel) in [(Palette.light, 0.42, 0.6, 0xf5f5f7, 0xf0f0f3, 0xffffff, 0xf2f2f5, 0xdcdce0, 0xc7c7cc, 0x007aff, 0xd9e9ff), (.dark, 0.45, 0.5, 0x1e1e1e, 0x323234, 0x2a2a2c, 0x242426, 0x3d3d40, 0x545458, 0x0a84ff, 0x0a3a6b)] {
            XCTAssertEqual(p.glass, veil); XCTAssertEqual(p.win, hex(win)); XCTAssertEqual(p.card, hex(face).opacity(card)); XCTAssertEqual(p.sf, hex(sf)); XCTAssertEqual(p.btn, hex(sf).opacity(0.75)); XCTAssertEqual(p.dim, hex(dim)); XCTAssertEqual(p.bd, hex(bd)); XCTAssertEqual(p.hair, hex(bd).opacity(0.7)); XCTAssertEqual(p.bs, hex(bs)); XCTAssertEqual(p.bar, .clear); XCTAssertEqual(p.pri, hex(pri)); XCTAssertEqual(p.sel, hex(sel))
        }
    }
    func hex(_ h: Int) -> Color { Color(.sRGB, red: Double(h >> 16) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }
    func testLightAndDarkLookLikeTheRestOfTheSuite() {
        for (p, win, pri, bd) in [(Palette.light, 0xf5f5f7, 0x007aff, 0xdcdce0), (.dark, 0x1e1e1e, 0x0a84ff, 0x3d3d40)] {
            XCTAssertTrue(p.mac); XCTAssertEqual(p.win, hex(win)); XCTAssertEqual(p.pri, hex(pri)); XCTAssertEqual(p.pt, hex(0xffffff)); XCTAssertEqual(p.bd, hex(bd)); XCTAssertEqual(p.bar, .clear); XCTAssertEqual(p.round, 10); XCTAssertEqual(p.hairline, 0.5)
        }
        XCTAssertEqual("OPEN PARCEL".words, "Open parcel")
    }
    /// Along a line just above the letters nothing may be drawn but the bar itself, so a box behind a label shows up at once.
    func testNothingIsDrawnBehindStatusTextAndPlainTabs() async throws {
        let m = model(), size = CGSize(width: 1200, height: 700), bar = NSHostingView(rootView: AnyView(EmptyView())); defer { NSApplication.shared.appearance = nil }; bar.frame.size = size
        let w = NSWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: size), styleMask: [.borderless], backing: .buffered, defer: false); w.isReleasedWhenClosed = false; w.contentView = bar
        for t in [Theme.dark, .light] {
            m.setTheme(t); m.tab = .pack; bar.rootView = AnyView(VStack(spacing: 0) { Header(m: m); StatusBar(m: m) }.frame(width: 1200, height: 91).background(m.palette.win).environment(\.pal, m.palette)); bar.frame.size = CGSize(width: 1200, height: 91); try await Task.sleep(for: .milliseconds(80)); bar.layoutSubtreeIfNeeded()
            let r = try XCTUnwrap(bar.bitmapImageRepForCachingDisplay(in: bar.bounds)); bar.cacheDisplay(in: bar.bounds, to: r); let k = Double(r.pixelsWide) / 1200
            func colours(_ y: Double, _ x: ClosedRange<Double>) -> Set<Int> { Set(stride(from: x.lowerBound, to: x.upperBound, by: 0.5).map { let c = r.colorAt(x: Int($0 * k), y: Int(y * k))!; return Int(c.redComponent * 255) << 16 | Int(c.greenComponent * 255) << 8 | Int(c.blueComponent * 255) }) }
            XCTAssertEqual(colours(60 + 8.5, 0...1199).count, 1, "\(t) status bar"); XCTAssertGreaterThan(colours(60 + 16, 0...1199).count, 5, "\(t) status text"); XCTAssertEqual(colours(60 + 24, 0...1199).count, 1, "\(t) status bar, below")
            XCTAssertLessThanOrEqual(colours(20, 160...1040).count, 4, "\(t) tabs: only the open tab is filled"); XCTAssertGreaterThan(colours(20, 160...1040).count, 1); XCTAssertEqual(colours(11, 160...1199).count, 1, "\(t) above the tabs")
        }
        w.contentView = nil; w.close()
    }
    func testHUDThemesKeepTheirShapeAndColours() {
        for p in [Palette.huddy, .slate] { XCTAssertNil(p.glass); XCTAssertFalse(p.mac); XCTAssertEqual(p.round, 4); XCTAssertEqual(p.hairline, 1); XCTAssertEqual(p.hair, p.bd); XCTAssertEqual(p.btn, p.sf) }
        for (p, want) in [(Palette.huddy, [0x9dc0e0, 0x7fa3c7, 0x38bdf8, 0x34d399, 0xfbbf24, 0xfb7185, 0xc084fc, 0x22d3ee]), (.slate, [0xa9b3bf, 0x8d96a1, 0x4493f8, 0x3fb950, 0xd29922, 0xf85149, 0xbc8cff, 0x56d4dd])] { for ((n, c), h) in zip(inks(p), want) { XCTAssertEqual(c, Color(.sRGB, red: Double(h >> 16) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255), "\(p.name) \(n)") } }
    }
}
