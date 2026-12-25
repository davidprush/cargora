// The whole way through the window's model: pack, check, place, undo.
import XCTest
@testable import CargoraCore
@testable import CargoraUI

@MainActor final class FlowTests: ModelCase {
    func testPackCheckPlaceUndo() async throws {
        let m = model(); XCTAssertTrue(m.history.entries.isEmpty); try write(from, "job/a.txt", "alpha"); try write(from, "job/.env", "x"); try write(to, "job/a.txt", "mine"); m.take([from.appendingPathComponent("job")]); try await idle(m)
        XCTAssertEqual(m.name, "job"); XCTAssertEqual(m.gathered.items.count, 1); XCTAssertEqual(m.gathered.skipped.map(\.path), ["job/.env"]); m.packNow(); try await idle(m); let i = try XCTUnwrap(m.packed); XCTAssertEqual(i.url.deletingLastPathComponent().path, m.store.parcels.path); XCTAssertEqual(m.picks, []); XCTAssertEqual(m.parcels.count, 1)
        m.toPlace(); XCTAssertEqual(m.tab, .pack, "nothing is checked yet"); m.take([i.url]); try await idle(m); XCTAssertEqual(m.tab, .inspect); XCTAssertTrue(m.inspection!.passed); m.toPlace(); m.setTarget(to); try await idle(m)
        XCTAssertFalse(m.canPlace); m.placeNow(); XCTAssertNil(m.busy); XCTAssertEqual(text(to, "job/a.txt"), "mine"); m.decide(m.plan!.differing[0], .replace); XCTAssertTrue(m.canPlace); m.placeNow(); try await idle(m); XCTAssertEqual(text(to, "job/a.txt"), "alpha"); XCTAssertEqual(m.plan?.same, 1)
        let e = try XCTUnwrap(m.lastPlaced); m.askUndo(e); try await idle(m); XCTAssertEqual(text(to, "job/a.txt"), "alpha", "undo asks first"); m.dialog!.action!(); try await idle(m); XCTAssertEqual(text(to, "job/a.txt"), "mine"); XCTAssertEqual(m.history.entries.map(\.kind), [.placed, .verified, .packed]); XCTAssertEqual(m.history.undoable, 0)
        m.finish(); let n = model(); XCTAssertEqual(n.history, m.history); XCTAssertEqual(n.parcels, m.parcels)
    }
    func testAParcelThatFailsCannotReachPlace() async throws {
        let m = try await demo(), bad = m.parcels.first { $0.name == "Lantern notes" }!; m.open(bad.url); try await idle(m); XCTAssertFalse(m.inspection!.passed); XCTAssertEqual([Verdict.mismatch, .missing, .extra].map(m.inspection!.count), [1, 1, 1]); m.toPlace(); XCTAssertEqual(m.tab, .inspect); m.setTarget(to); XCTAssertNil(m.plan); XCTAssertFalse(m.canPlace); XCTAssertEqual(tree(to), [])
    }
    func testARefusedParcelReplacesTheOpenOne() async throws {
        let m = try await demo(); m.open(m.parcels.first { $0.name == "Harbour release" }!.url); try await idle(m); m.setTarget(desk); try await idle(m); XCTAssertNotNil(m.plan); let junk = dir.appendingPathComponent("junk.cargora"); try fm.createDirectory(at: junk, withIntermediateDirectories: true)
        m.take([junk]); try await idle(m); XCTAssertNil(m.inspection); XCTAssertNil(m.plan); XCTAssertEqual(m.refused?.name, "junk.cargora"); XCTAssertFalse(m.canPlace)
    }
    func testIncludingAKeyLikeFileAsksFirst() async throws {
        let m = model(); let k = try write(from, "id_card.png", "x"); m.addPicks([k]); try await idle(m); XCTAssertFalse(m.canPack); m.askInclude(m.gathered.skipped[0]); XCTAssertTrue(m.gathered.items.isEmpty); XCTAssertTrue(m.dialog!.bad); m.dialog!.action!(); try await idle(m); XCTAssertEqual(m.gathered.items.count, 1); m.leaveOut(m.gathered.items[0]); try await idle(m); XCTAssertTrue(m.gathered.items.isEmpty)
    }
    func testDemoGoesAwayCompletelyAndLeavesOwnWork() async throws {
        let m = model(); try m.routes.add("Mine", "Yours"); let f = try write(from, "own.txt", "x"); m.addPicks([f]); try await idle(m); m.packNow(); try await idle(m); let own = m.packed!.url; m.addDemo(); try await idle(m); XCTAssertTrue(m.hasDemo); XCTAssertEqual(m.parcels.count, 4)
        m.removeDemo(); XCTAssertFalse(m.hasDemo); XCTAssertEqual(m.parcels.map(\.url.path), [own.path]); XCTAssertEqual(m.history.entries.count, 1); XCTAssertEqual(m.routes.routes.count, 1); XCTAssertEqual(m.picks, []); XCTAssertFalse(fm.fileExists(atPath: data.appendingPathComponent("Demo").path)); XCTAssertEqual(tree(m.store.backups), [])
    }
    func testADemoParcelPlacedInARealFolderCanStillBeUndone() async throws {
        let m = try await demo(); m.open(m.parcels.first { $0.name == "Harbour release" }!.url); try await idle(m); m.setTarget(to); try await idle(m); m.placeNow(); try await idle(m); XCTAssertEqual(tree(to).filter { $0.contains(".") }.count, 6); m.removeDemo(); XCTAssertEqual(m.history.undoable, 1); m.askUndo(m.history.entries[0]); try await idle(m); m.dialog!.action!(); try await idle(m); XCTAssertEqual(tree(to), [])
    }
    func testClearingTheHistoryAsksAndDropsBackups() async throws { let m = try await demo(); XCTAssertFalse(tree(m.store.backups).isEmpty); m.askClearHistory(); XCTAssertEqual(m.history.entries.count, 6); XCTAssertTrue(m.dialog!.text.contains("no longer be possible")); m.dialog!.action!(); XCTAssertEqual(m.history.entries.count, 0); XCTAssertEqual(tree(m.store.backups), []) }
    func testChoicesAreForgottenWhenTheFileThereChanges() async throws {
        let m = try await demo(); m.open(m.parcels.first { $0.name == "Harbour release" }!.url); try await idle(m); m.setTarget(desk); try await idle(m); let r = m.plan!.differing[0]; m.decide(r, .replace); m.makePlan(); try await idle(m); XCTAssertEqual(m.choices, [r.id: .replace]); try write(desk, r.id, "new work"); m.makePlan(); try await idle(m); XCTAssertEqual(m.choices, [:]); XCTAssertFalse(m.canPlace)
    }
    func testParcelsGoToTheChosenFolder() async throws { let m = model(), f = try write(from, "own.txt", "x"); m.setParcelFolder(to); m.addPicks([f]); try await idle(m); m.packNow(); try await idle(m); XCTAssertEqual(tree(to).first, "own.cargora"); m.setParcelFolder(nil); XCTAssertEqual(m.parcelFolder, m.store.parcels); m.setTheme(.slate); m.finish(); XCTAssertEqual(model().palette, .slate) }
    func testRouteOnTheParcel() async throws { let m = model(); m.from = "Studio"; m.to = "x@y"; m.addRoute(); XCTAssertNotNil(m.routeProblem); XCTAssertEqual(m.from, "Studio"); m.to = "Workshop"; m.addRoute(); XCTAssertNil(m.routeProblem); m.packFor(m.currentRoute!); m.addPicks([try write(from, "a.txt", "x")]); try await idle(m); m.packNow(); try await idle(m); XCTAssertEqual(m.packed?.manifest.to, "Workshop"); XCTAssertEqual(m.parcels(on: m.routes.routes[0]).count, 1) }
}
