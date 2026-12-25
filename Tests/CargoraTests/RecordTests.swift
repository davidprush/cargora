import XCTest
@testable import CargoraCore

final class RecordTests: FileCase {
    func testRoutesAreLabelsOnly() throws {
        var b = RouteBook(); try b.add(" Studio ", "Workshop"); XCTAssertEqual(b.routes[0].label, "Studio → Workshop")
        for (x, y) in [("", "a"), ("studio", "WORKSHOP"), ("me@studio", "b"), ("10.0.0.7", "b"), ("ssh://x", "b"), ("studio.local", "b"), (String(repeating: "a", count: 41), "b")] { XCTAssertThrowsError(try b.add(x, y), x) }
        XCTAssertEqual(b.routes.count, 1); b.remove(b.routes[0].id); XCTAssertEqual(b, RouteBook())
    }
    func testHistoryIsNewestFirstAndKeepsWhatCanBeUndone() throws {
        let i = try sample(); var h = History(); let t = Date(timeIntervalSince1970: 1_800_000_000); var p = try Placer.place(try Plan.make(i, in: to), [:], backups: backups, now: t); h.add(p); for n in 1...(History.most + 5) { h.add(Entry(.verified, i, at: t + Double(n))) }
        XCTAssertEqual(h.entries.count, History.most); XCTAssertEqual(h.entries.last?.id, p.id); XCTAssertGreaterThan(h.entries[0].date, h.entries[1].date); XCTAssertEqual(h.undoable, 1); p.placement = try Placer.undo(p.placement!, backups: backups); h.update(p.placement!); XCTAssertEqual(h.undoable, 0)
    }
    func testSavedDataComesBackAndIsPrivate() throws {
        let u = dir.appendingPathComponent("store"), s = Store(folder: u), i = try sample(); var h = History(), r = RouteBook(), p = Preferences(); h.add(Entry(.packed, i, at: Date(timeIntervalSince1970: 1_800_000_000))); try r.add("A", "B"); p.theme = "huddy-slate"; p.parcels = "/tmp/x"; s.save(.history, h); s.save(.routes, r); s.save(.settings, p); s.flush(); XCTAssertNil(s.problem)
        let n = Store(folder: u); XCTAssertEqual(n.load(.history, or: History()), h); XCTAssertEqual(n.load(.routes, or: RouteBook()), r); XCTAssertEqual(n.load(.settings, or: Preferences()), p)
        func mode(_ u: URL) throws -> Int { (try fm.attributesOfItem(atPath: u.path)[.posixPermissions] as! NSNumber).intValue }; XCTAssertEqual(try mode(u), 0o700); XCTAssertEqual(try mode(s.url(.history)), 0o600)
        try "{broken".write(to: s.url(.routes), atomically: true, encoding: .utf8); XCTAssertEqual(n.load(.routes, or: RouteBook()), RouteBook()); XCTAssertTrue(tree(u).contains { $0.hasPrefix("routes-damaged") })
    }
    func testHistoryWithAPathThatLeavesTheFolderIsRefused() throws {
        let i = try sample(); var h = History(); h.add(try Placer.place(try Plan.make(i, in: to), [:], backups: backups)); XCTAssertTrue(History.isSound(h))
        let bad = String(decoding: try JSONEncoder().encode(h), as: UTF8.self).replacingOccurrences(of: "job\\/a.txt", with: "..\\/a.txt"); XCTAssertFalse(History.isSound(try JSONDecoder().decode(History.self, from: Data(bad.utf8))))
    }
    func testDemoIsMadeUpAndStaysInItsFolder() throws {
        let h = dir.appendingPathComponent("demo"), before = tree(from) + tree(to), d = try Demo.build(in: h, backups: backups); XCTAssertEqual(tree(from) + tree(to), before); XCTAssertEqual(d.entries.count, 6); XCTAssertEqual(d.entries.filter { $0.kind == .verified }.map(\.passed), [false, true]); XCTAssertTrue(try Inspector.inspect(d.ready).passed)
        let g = Gathered.scan([d.outgoing]); XCTAssertEqual(g.items.count, 6); XCTAssertEqual(g.skipped.count, 2); XCTAssertEqual(try Plan.make(try Inspector.inspect(d.ready), in: d.desk).differing.count, 1)
    }
}
