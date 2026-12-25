// Draws every tab in every theme and several sizes from the made-up demo data. Set CARGORA_RENDERS to keep the pictures.
import XCTest
import SwiftUI
@testable import CargoraCore
@testable import CargoraUI

@MainActor final class WindowTests: ModelCase {
    static let sizes: [(String, CGSize)] = [("standard", CGSize(width: 1400, height: 780)), ("large", CGSize(width: 1920, height: 1080)), ("smallest", CGSize(width: 1200, height: 700))]

    /// Halfway through a day's work: a folder chosen, a parcel checked, and a folder compared.
    func used() async throws -> AppModel {
        time = Calendar.current.date(bySettingHour: 15, minute: 42, second: 0, of: time)!
        let m = try await demo(); m.open(m.parcels.first { $0.name == "Harbour release" }!.url); try await idle(m); m.setTarget(desk); try await idle(m); m.entry = m.history.entries.first { $0.kind == .placed }?.id; m.said = nil; PathStandIn.scratch = data.path; return m
    }
    func picture(_ m: AppModel, _ name: String, _ size: CGSize) async throws -> NSBitmapImageRep {
        _ = NSApplication.shared; Flex.tooWide = []; Whole.drawn = [:]; Whole.shown = []
        let v = NSHostingView(rootView: RootView(m, lights: true).frame(width: size.width, height: size.height))
        let win = NSWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        win.isReleasedWhenClosed = false; win.contentView = v; v.frame.size = size; v.layoutSubtreeIfNeeded()
        for _ in 0..<4 { try await Task.sleep(for: .milliseconds(30)); v.layoutSubtreeIfNeeded() }
        let k = 1.5, r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * k), pixelsHigh: Int(size.height * k), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        r.size = size; v.cacheDisplay(in: v.bounds, to: r); XCTAssertEqual(v.fittingSize, size, "\(name) does not fit the window"); XCTAssertEqual(Flex.tooWide, [], "\(name) has a card that spills over"); XCTAssertEqual(Whole.drawn.filter { !$0.value }.map(\.key), [], "\(name) cuts a text that must be whole")
        if let out = ProcessInfo.processInfo.environment["CARGORA_RENDERS"] {
            let u = URL(fileURLWithPath: "\(out)/\(name).png"); try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
            try (r.converting(to: .sRGB, renderingIntent: .default) ?? r).representation(using: .png, properties: [:])!.write(to: u)
        }
        win.orderOut(nil); win.contentView = nil; return r
    }
    /// A picture counts only when every side of the window has something drawn on it.
    func check(_ r: NSBitmapImageRep, _ name: String) {
        func rgb(_ x: Int, _ y: Int) -> Int { r.colorAt(x: x, y: y).map { Int($0.redComponent * 31) << 10 | Int($0.greenComponent * 31) << 5 | Int($0.blueComponent * 31) } ?? 0 }
        for (i, b) in [(0.0, 0.15, 0.18, 0.95), (0.2, 0.2, 0.6, 0.9), (0.6, 0.2, 1.0, 0.9), (0.0, 0.0, 1.0, 0.12), (0.0, 0.96, 1.0, 1.0)].enumerated() {
            var seen = Set<Int>()
            for y in stride(from: Int(b.1 * Double(r.pixelsHigh)), to: Int(b.3 * Double(r.pixelsHigh)), by: 5) { for x in stride(from: Int(b.0 * Double(r.pixelsWide)), to: Int(b.2 * Double(r.pixelsWide)), by: 5) { seen.insert(rgb(x, y)) } }
            XCTAssertGreaterThan(seen.count, 6, "\(name) region \(i) looks empty")
        }
    }
    func testEveryTabInEveryThemeAtEverySize() async throws {
        let m = try await used()
        for (label, size) in Self.sizes { for (t, p) in [("huddy", Theme.huddy), ("slate", .slate), ("light", .light), ("dark", .dark)] { m.setTheme(p); for (i, tab) in Tab.allCases.enumerated() { m.tab = tab; let n = "\(label)/\(t)-0\(i + 1)-\(tab.rawValue)"; check(try await picture(m, n, size), n) } } }
    }
    /// Changes every line of the history, which the app itself never does.
    func edit(_ m: AppModel, _ change: (inout [String: Any]) -> Void) throws {
        var h = try XCTUnwrap(try JSONSerialization.jsonObject(with: JSONEncoder().encode(m.history)) as? [String: Any]); h["entries"] = (h["entries"] as? [[String: Any]])?.map { var e = $0; change(&e); return e }
        m.history = try JSONDecoder().decode(History.self, from: JSONSerialization.data(withJSONObject: h))
    }
    func testHistoryShowsEveryCountInTheSmallestWindow() async throws {
        let m = try await used(), all = "1 mismatch, 1 missing, 1 extra"; m.tab = .history
        for t in [Theme.dark, .light, .huddy, .slate] { m.setTheme(t); _ = try await picture(m, "history/\(t.rawValue)", Self.sizes[2].1); XCTAssertEqual(Whole.drawn[all], true, t.name); XCTAssertEqual(Whole.shown, ["6 files", "5 files", "4 files", all, "3 added, 1 replaced"], t.name) }
        // The widest time of day still leaves room for the whole line.
        time = Calendar.current.date(bySettingHour: 23, minute: 58, second: 0, of: time)!; try edit(m) { $0["date"] = self.time.timeIntervalSinceReferenceDate }
        _ = try await picture(m, "history/late", Self.sizes[2].1); XCTAssertEqual(Whole.drawn[all], true); XCTAssertTrue(Whole.shown.contains(all)); XCTAssertFalse(Whole.shown.contains("3 problems"))
    }
    func testHistoryShortensTheCountsBeforeCuttingThem() async throws {
        let m = try await used(), e = try XCTUnwrap(m.history.entries.first { $0.extra > 0 }); m.tab = .history
        try edit(m) { $0["name"] = String(repeating: "Lantern notes ", count: 9) }
        _ = try await picture(m, "history/long-name", Self.sizes[2].1); XCTAssertEqual(Whole.drawn["3 problems"], true); XCTAssertTrue(Whole.shown.contains("3 problems")); XCTAssertFalse(Whole.shown.contains(e.brief))
        // The check itself notices a cut text.
        Whole.drawn = [:]; let v = NSHostingView(rootView: Whole(name: "cut") { Note(e.brief) }.frame(width: 120, height: 30)); v.frame.size = CGSize(width: 120, height: 30); v.layoutSubtreeIfNeeded(); XCTAssertEqual(Whole.drawn["cut"], false)
    }
    func testOtherStates() async throws {
        let size = Self.sizes[2].1; var m = model(); for t in Tab.allCases { m.tab = t; _ = try await picture(m, "states/first-\(t.rawValue)", size) }
        m = try await used(); m.setTheme(.slate); m.askClearHistory(); m.tab = .history; _ = try await picture(m, "states/dialog", size); m.dialog = nil; m.setTheme(.huddy)
        m.tab = .pack; m.packNow(); try await idle(m); _ = try await picture(m, "states/packed", size); m.tab = .place; m.decideAll(.replace); _ = try await picture(m, "states/place-decided", size); m.placeNow(); try await idle(m); _ = try await picture(m, "states/placed", size)
        m.open(m.parcels.first { $0.name == "Lantern notes" }!.url); try await idle(m); _ = try await picture(m, "states/inspect-failed", size); m.tab = .place; _ = try await picture(m, "states/place-locked", size)
        m.busy = Busy(title: "Packing", meter: Meter(), fraction: 0.62, shown: true); _ = try await picture(m, "states/busy", size); m.busy = nil
        let junk = dir.appendingPathComponent("junk.cargora"); try fm.createDirectory(at: junk, withIntermediateDirectories: true); m.open(junk); try await idle(m); _ = try await picture(m, "states/refused", size)
    }
    func testVeryLongNamesStayInsideTheWindow() async throws {
        let m = model(), w = String(repeating: "W", count: 40), long = String(repeating: "long name ", count: 18); try m.routes.add(w, w + "") ; for i in 0..<60 { try write(from, "job/\(long)/\(long)/\(i) \(long).txt", "\(i)") }; try write(from, "job/\(long).pem", "x"); try write(to, "job/\(long)/\(long)/0 \(long).txt", "mine")
        m.addPicks([from.appendingPathComponent("job")]); try await idle(m); m.name = String(repeating: "Wide ", count: 20); m.note = String(repeating: "note ", count: 390); m.route = m.routes.routes[0].id; m.packNow(); try await idle(m); let u = try XCTUnwrap(m.packed).url; m.addPicks([from.appendingPathComponent("job")]); try await idle(m); m.route = m.routes.routes[0].id
        m.open(u); try await idle(m); m.setTarget(to); try await idle(m); for t in Tab.allCases { m.tab = t; check(try await picture(m, "long/\(t.rawValue)", Self.sizes[2].1), "long \(t.rawValue)") }
    }
    func testThemesMatchTheSuite() {
        XCTAssertEqual(Palette.huddy.name, "HUDdy"); XCTAssertEqual(Palette.slate.name, "HUDdy Slate"); XCTAssertNil(Palette.huddy.glass); XCTAssertNil(Palette.slate.glass)
        XCTAssertEqual(Palette.huddy.ac, Color(.sRGB, red: 0x38 / 255.0, green: 0xbd / 255.0, blue: 0xf8 / 255.0)); XCTAssertEqual(Palette.slate.win, Color(.sRGB, red: 0x0d / 255.0, green: 0x11 / 255.0, blue: 0x17 / 255.0))
    }
}
