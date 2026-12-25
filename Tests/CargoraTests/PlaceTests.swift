import XCTest
@testable import CargoraCore

final class PlaceTests: FileCase {
    func plan(_ i: Inspection) throws -> Plan { try Plan.make(i, in: to) }
    func testPlacesVerifiedFilesOnlyInTheChosenFolder() throws {
        let i = try sample(), outside = tree(from), e = try Placer.place(try plan(i), [:], backups: backups)
        XCTAssertEqual(tree(to), ["job", "job/a.txt", "job/b.txt", "job/sub", "job/sub/c.txt"]); XCTAssertEqual(text(to, "job/sub/c.txt"), "charlie"); XCTAssertEqual(tree(from), outside); XCTAssertEqual(e.placement?.added, 3); XCTAssertEqual(e.placement?.finished, true)
    }
    func testSilentOverwriteIsRefused() throws {
        let i = try sample(); try write(to, "job/a.txt", "mine"); let p = try plan(i), r = p.differing
        guard case .differs(let e) = r[0].state else { return XCTFail() }
        XCTAssertEqual(r.map(\.id), ["job/a.txt"]); XCTAssertEqual(e.sha, Disk.sha(Data("mine".utf8))); XCTAssertNotEqual(e.sha, r[0].file.sha256); XCTAssertFalse(p.isReady([:]))
        XCTAssertTrue(refusal { _ = try Placer.place(p, [:], backups: backups) }.contains("Choose Replace or Keep")); XCTAssertEqual(tree(to), ["job", "job/a.txt"]); XCTAssertEqual(text(to, "job/a.txt"), "mine")
    }
    func testKeepAndReplaceDoWhatTheySay() throws {
        let i = try sample(); try write(to, "job/a.txt", "mine"); try write(to, "job/b.txt", "also mine")
        let e = try Placer.place(try plan(i), ["job/a.txt": .keep, "job/b.txt": .replace], backups: backups); XCTAssertEqual(text(to, "job/a.txt"), "mine"); XCTAssertEqual(text(to, "job/b.txt"), "bravo"); XCTAssertEqual(e.placement?.kept, 1); XCTAssertEqual(e.placement?.replaced, 1)
        XCTAssertEqual(try String(contentsOf: Placer.home(backups, e.placement!.id).appendingPathComponent("0"), encoding: .utf8), "also mine")
    }
    func testAFileThatChangesAfterComparingIsNotReplaced() throws {
        let i = try sample(); try write(to, "job/a.txt", "mine"); let p = try plan(i); try write(to, "job/a.txt", "newer work")
        XCTAssertTrue(refusal { _ = try Placer.place(p, ["job/a.txt": .replace], backups: backups) }.contains("changed after")); XCTAssertEqual(tree(to), ["job", "job/a.txt"]); XCTAssertEqual(text(to, "job/a.txt"), "newer work"); XCTAssertEqual(tree(backups), [])
    }
    func testAFileThatAppearsAfterComparingIsNotReplaced() throws {
        let i = try sample(), p = try plan(i); try write(to, "job/sub/c.txt", "appeared"); XCTAssertThrowsError(try Placer.place(p, [:], backups: backups)); XCTAssertEqual(tree(to), ["job", "job/sub", "job/sub/c.txt"]); XCTAssertEqual(text(to, "job/sub/c.txt"), "appeared")
    }
    func testAParcelThatChangesAfterCheckingIsNotPlaced() throws {
        let i = try sample(); try write(to, "job/b.txt", "mine"); let p = try plan(i); try "charliE".write(to: inside(i, "job/sub/c.txt"), atomically: false, encoding: .utf8)
        XCTAssertTrue(refusal { _ = try Placer.place(p, ["job/b.txt": .replace], backups: backups) }.contains("changed after it was checked")); XCTAssertEqual(tree(to), ["job", "job/b.txt"]); XCTAssertEqual(text(to, "job/b.txt"), "mine")
        let j = try sample(), q = try plan(j); try tamper(j) { $0["note"] = "x" }; XCTAssertTrue(refusal { _ = try Placer.place(q, ["job/b.txt": .replace], backups: backups) }.contains("Check it again"))
    }
    func testAFailurePartWayPutsEverythingBack() throws {
        try write(to, "a", "one"); try write(to, "b", "two"); try write(to, "d", "in the way"); let s: [Swapper.Step] = [.init(path: "a", kind: .replace, leaving: Disk.sha(Data("one".utf8))), .init(path: "new/c", kind: .add, leaving: nil), .init(path: "b", kind: .remove, leaving: Disk.sha(Data("two".utf8))), .init(path: "d", kind: .add, leaving: nil)]
        XCTAssertThrowsError(try Swapper(Dir(to), tag: "t").run(s, Meter()) { n, f in try f.write(Data("\(n)".utf8)) }); XCTAssertEqual(tree(to), ["a", "b", "d"]); XCTAssertEqual(text(to, "a"), "one"); XCTAssertEqual(text(to, "b"), "two"); XCTAssertEqual(text(to, "d"), "in the way")
    }
    func testLinksAndFoldersInTheWayBlock() throws {
        let i = try sample(); try write(dir, "elsewhere/keep", "x"); try fm.createSymbolicLink(at: to.appendingPathComponent("job"), withDestinationURL: dir.appendingPathComponent("elsewhere")); var p = try plan(i); XCTAssertEqual(p.blocked, 3); XCTAssertThrowsError(try Placer.place(p, [:], backups: backups)); XCTAssertEqual(tree(dir.appendingPathComponent("elsewhere")), ["keep"])
        try fm.removeItem(at: to.appendingPathComponent("job")); try write(to, "job/a.txt/inner", "x"); try fm.createSymbolicLink(at: to.appendingPathComponent("job/b.txt"), withDestinationURL: dir.appendingPathComponent("elsewhere/keep")); p = try plan(i); XCTAssertEqual(p.blocked, 2)
    }
    func testAFolderSwappedForALinkAfterComparingIsNotFollowed() throws {
        let i = try sample(); try write(to, "job/x", "x"); let p = try plan(i); try fm.removeItem(at: to.appendingPathComponent("job")); try write(dir, "elsewhere/keep", "x"); try fm.createSymbolicLink(at: to.appendingPathComponent("job"), withDestinationURL: dir.appendingPathComponent("elsewhere")); XCTAssertThrowsError(try Placer.place(p, [:], backups: backups)); XCTAssertEqual(tree(dir.appendingPathComponent("elsewhere")), ["keep"])
    }
    func testFoldersThatAreNotAllowed() throws {
        let i = try sample(); XCTAssertThrowsError(try Plan.make(i, in: i.url.appendingPathComponent("Files"))); let s = dir.appendingPathComponent("home/.ssh"); try fm.createDirectory(at: s, withIntermediateDirectories: true); XCTAssertTrue(refusal { _ = try Plan.make(i, in: s) }.contains("private keys")); XCTAssertThrowsError(try Plan.make(i, in: dir.appendingPathComponent("nowhere")))
    }
    func testUndoRemovesAddedAndRestoresReplaced() throws {
        let i = try sample(), old = try write(to, "job/a.txt", "mine"); try fm.setAttributes([.posixPermissions: 0o640, .modificationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: old.path)
        let e = try Placer.place(try plan(i), ["job/a.txt": .replace], backups: backups); XCTAssertEqual(text(to, "job/a.txt"), "alpha"); let u = try Placer.undo(e.placement!, backups: backups)
        XCTAssertEqual(tree(to), ["job", "job/a.txt"]); XCTAssertEqual(text(to, "job/a.txt"), "mine"); XCTAssertNotNil(u.undone); XCTAssertEqual(tree(backups), []); let a = try fm.attributesOfItem(atPath: old.path); XCTAssertEqual((a[.posixPermissions] as! NSNumber).intValue, 0o640); XCTAssertEqual(a[.modificationDate] as? Date, Date(timeIntervalSince1970: 1_700_000_000)); XCTAssertThrowsError(try Placer.undo(u, backups: backups))
    }
    func testUndoLeavesFilesThatChangedSince() throws {
        let i = try sample(); try write(to, "job/a.txt", "mine"); let e = try Placer.place(try plan(i), ["job/a.txt": .replace], backups: backups), p = e.placement!; try write(to, "job/a.txt", "edited later"); try write(to, "job/other.txt", "not Cargora's")
        XCTAssertEqual(try Placer.changed(p), ["job/a.txt"]); XCTAssertThrowsError(try Placer.undo(p, backups: backups)); XCTAssertEqual(text(to, "job/b.txt"), "bravo")
        let u = try Placer.undo(p, backups: backups, leaveChanged: true); XCTAssertEqual(tree(to), ["job", "job/a.txt", "job/other.txt"]); XCTAssertEqual(text(to, "job/a.txt"), "edited later"); XCTAssertEqual(u.left, ["job/a.txt"]); XCTAssertFalse(tree(backups).isEmpty, "the earlier version is still kept")
    }
    func testUndoStopsWhenABackupIsDamagedOrGone() throws {
        let i = try sample(); try write(to, "job/a.txt", "mine"); let p = try Placer.place(try plan(i), ["job/a.txt": .replace], backups: backups).placement!, b = Placer.home(backups, p.id).appendingPathComponent("0"), before = tree(to)
        try "minE".write(to: b, atomically: true, encoding: .utf8); XCTAssertTrue(refusal { _ = try Placer.undo(p, backups: backups) }.contains("damaged")); XCTAssertEqual(tree(to), before); XCTAssertEqual(text(to, "job/a.txt"), "alpha"); try fm.removeItem(at: b); XCTAssertThrowsError(try Placer.undo(p, backups: backups)); XCTAssertEqual(tree(to), before)
    }
    func testAPlacementCutOffByAPowerCutCanBeUndone() throws {
        let i = try sample(); try write(to, "job/a.txt", "mine"); let e = try Placer.place(try plan(i), ["job/a.txt": .replace], backups: backups); try fm.removeItem(at: to.appendingPathComponent("job/sub")); try write(to, "job/" + Swapper.temp(e.placement!.tag, 1), "half")
        let r = Placer.recovered(backups, known: []); XCTAssertEqual(r.count, 1); XCTAssertEqual(Placer.recovered(backups, known: [e.placement!.id]).count, 0); _ = try Placer.undo(r[0].placement!, backups: backups); XCTAssertEqual(tree(to), ["job", "job/a.txt"]); XCTAssertEqual(text(to, "job/a.txt"), "mine")
    }
    func testDownloadMarkAndPermissionsAreKept() throws {
        let a = try write(from, "run.sh", "echo hi"), b = try write(from, "plain.txt", "x"); try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: a.path); mark(a, "0083;00000000;Demo;"); let i = try Inspector.inspect(Packer.pack(Order(name: "n", items: Gathered.scan([a, b]).items), into: parcels).url)
        mark(i.url, "0081;00000000;Sent;"); _ = try Placer.place(try plan(i), [:], backups: backups); XCTAssertEqual(mark(to.appendingPathComponent("run.sh")), "0083;00000000;Demo;"); XCTAssertEqual(mark(to.appendingPathComponent("plain.txt")), "0081;00000000;Sent;")
        XCTAssertTrue(fm.isExecutableFile(atPath: to.appendingPathComponent("run.sh").path)); XCTAssertFalse(fm.isExecutableFile(atPath: to.appendingPathComponent("plain.txt").path)); XCTAssertFalse(fm.isExecutableFile(atPath: i.url.appendingPathComponent("Files/run.sh").path), "nothing inside a parcel can be run")
    }
    func testPlacingTwiceDoesNothing() throws { let i = try sample(); _ = try Placer.place(try plan(i), [:], backups: backups); let p = try plan(i); XCTAssertEqual(p.same, 3); XCTAssertFalse(p.isReady([:])); XCTAssertThrowsError(try Placer.place(p, [:], backups: backups)) }
    func testStoppingPlacesNothing() throws { let i = try sample(), p = try plan(i), m = Meter(); m.stop(); XCTAssertThrowsError(try Placer.place(p, [:], backups: backups, m)); XCTAssertEqual(tree(to), []); XCTAssertEqual(tree(backups), []) }
}
