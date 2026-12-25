import XCTest
@testable import CargoraCore

final class InspectTests: FileCase {
    func again(_ i: Inspection) throws -> Inspection { try Inspector.inspect(i.url) }
    func testChecksumMismatchIsFound() throws {
        let i = try sample(); try "alphA".write(to: inside(i, "job/a.txt"), atomically: false, encoding: .utf8); let r = try again(i)   // the same length
        XCTAssertFalse(r.passed); XCTAssertEqual(r.count(.mismatch), 1); let row = r.rows.first { $0.verdict == .mismatch }!; XCTAssertEqual(row.path, "job/a.txt"); XCTAssertEqual(row.expected, i.manifest.files[0].sha256); XCTAssertNotEqual(row.found, row.expected)
        XCTAssertTrue(refusal { _ = try Plan.make(r, in: to) }.contains("not passed"))
    }
    func testMissingFileIsFound() throws {
        let i = try sample(); try fm.removeItem(at: inside(i, "job/b.txt")); try fm.removeItem(at: inside(i, "job/sub")); let r = try again(i)
        XCTAssertEqual(r.rows.filter { $0.verdict == .missing }.map(\.path), ["job/b.txt", "job/sub/c.txt"]); XCTAssertFalse(r.passed); XCTAssertThrowsError(try Plan.make(r, in: to))
    }
    func testExtraFileIsFound() throws {
        let i = try sample(); try write(i.url, "Files/job/added.txt", "x"); try write(i.url, "top.txt", "x"); let r = try again(i)
        XCTAssertEqual(Set(r.rows.filter { $0.verdict == .extra }.map(\.path)), ["job/added.txt", "top.txt"]); XCTAssertEqual(r.count(.pass), 3); XCTAssertFalse(r.passed); XCTAssertThrowsError(try Plan.make(r, in: to))
    }
    func testAnUnreadParcelNeverCountsAsPassed() throws { let i = try Inspector.inspect(sample().url, content: false); XCTAssertFalse(i.passed); XCTAssertThrowsError(try Plan.make(i, in: to)) }
    func testFinderFilesDoNotFailAParcelAndAreNotPlaced() throws {
        let i = try sample(); try write(i.url, ".DS_Store", "x"); try write(i.url, "Files/job/._a.txt", "x"); let r = try again(i); XCTAssertTrue(r.passed); XCTAssertEqual(r.ignored.count, 2)
        _ = try Placer.place(try Plan.make(r, in: to), [:], backups: backups); XCTAssertFalse(tree(to).contains { $0.contains("._") || $0.contains("DS_Store") })
        try write(i.url, "Files/job/._lonely", "x"); XCTAssertFalse(try again(i).passed)
    }
    func testPathsThatLeaveTheFolderAreRefused() throws {
        for p in ["../outside.txt", "job/../../outside.txt", "/etc/hosts", "job//a.txt", "./a.txt", "job/.", "", "job/a.txt/", "a\u{0}b", "a\nb", "photo\u{202E}gpj.exe", String(repeating: "a", count: 300), ".ssh/authorized_keys", "x/.SSH/config", ".ſſh/config", ".s\u{200C}sh/config"] {
            let i = try sample(); try tamper(i) { var f = $0["files"] as! [[String: Any]]; f[0]["path"] = p; $0["files"] = f }
            XCTAssertTrue(refusal { _ = try Inspector.inspect(i.url) }.contains("refused"), p); try fm.removeItem(at: i.url)
        }
        XCTAssertNil(SafePath.problem("a/..b/c..txt")); XCTAssertNil(SafePath.problem("Café ☕️/naïve 👩‍👩‍👧.txt"))
        XCTAssertThrowsError(try Dir(to).walk("../x")); XCTAssertThrowsError(try Dir(to).walk("/etc/hosts"))
        XCTAssertEqual(tree(dir).filter { $0.contains("outside") }, [])
    }
    func testManifestsThatContradictThemselvesAreRefused() throws {
        let edits: [(String, (inout [[String: Any]]) -> Void)] = [
            ("same path twice", { $0[1]["path"] = "job/a.txt" }), ("same path in another case", { $0[1]["path"] = "JOB/A.TXT" }), ("file and folder", { $0[1]["path"] = "job/a.txt/x" }),
            ("bad checksum", { $0[0]["sha256"] = "zz" }), ("negative size", { $0[0]["size"] = -1 }), ("huge size", { $0[0]["size"] = Int64.max }), ("no files", { $0 = [] })]
        for (n, e) in edits { let i = try sample(); try tamper(i) { var f = $0["files"] as! [[String: Any]]; e(&f); $0["files"] = f }; XCTAssertTrue(refusal { _ = try Inspector.inspect(i.url) }.contains("refused"), n); try fm.removeItem(at: i.url) }
        let i = try sample(); try tamper(i) { $0["version"] = 9 }; XCTAssertTrue(refusal { _ = try Inspector.inspect(i.url) }.contains("newer"))
        try "nonsense".write(to: i.url.appendingPathComponent("manifest.json"), atomically: true, encoding: .utf8); XCTAssertThrowsError(try Inspector.inspect(i.url)); XCTAssertThrowsError(try Inspector.inspect(from)); XCTAssertThrowsError(try Inspector.inspect(dir.appendingPathComponent("nowhere")))
    }
    func testLinksInsideAParcelAreNotFollowed() throws {
        let i = try sample(); try write(dir, "secret", "alpha"); try fm.removeItem(at: inside(i, "job/a.txt")); try fm.createSymbolicLink(at: inside(i, "job/a.txt"), withDestinationURL: dir.appendingPathComponent("secret"))
        try write(dir, "elsewhere/c.txt", "charlie"); try fm.removeItem(at: inside(i, "job/sub")); try fm.createSymbolicLink(at: inside(i, "job/sub"), withDestinationURL: dir.appendingPathComponent("elsewhere"))
        let r = try again(i); XCTAssertEqual(r.rows.first { $0.path == "job/a.txt" }?.verdict, .mismatch, "the right contents behind a link still do not count"); XCTAssertNotEqual(r.rows.first { $0.path == "job/sub/c.txt" }?.verdict, .pass); XCTAssertEqual(r.count(.extra), 1); XCTAssertFalse(r.passed)
        let j = try sample(); try fm.moveItem(at: j.url.appendingPathComponent("manifest.json"), to: dir.appendingPathComponent("m")); try fm.createSymbolicLink(at: j.url.appendingPathComponent("manifest.json"), withDestinationURL: dir.appendingPathComponent("m")); XCTAssertThrowsError(try Inspector.inspect(j.url))
    }
    func testInspectingChangesNothing() throws { let i = try sample(), before = tree(dir); _ = try again(i); XCTAssertEqual(tree(dir), before) }
    func testTheCodeChangesWithTheManifest() throws { let i = try sample(); XCTAssertEqual(try again(i).code, i.code); XCTAssertEqual(i.code.count, 64); try tamper(i) { $0["note"] = "changed" }; XCTAssertNotEqual(try again(i).code, i.code) }
}
