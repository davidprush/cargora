import XCTest
@testable import CargoraCore

final class PackTests: FileCase {
    func testParcelHoldsFilesManifestAndRealChecksums() throws {
        let i = try sample(); XCTAssertEqual(i.manifest.files.map(\.path), ["job/a.txt", "job/b.txt", "job/sub/c.txt"])
        XCTAssertEqual(i.manifest.files[0].sha256, "8ed3f6ad685b959ead7022518e1af76cd816f8e8ec7ccdda1ed4018e8f2223f8")   // from: printf alpha | shasum -a 256
        XCTAssertEqual(try String(contentsOf: inside(i, "job/sub/c.txt"), encoding: .utf8), "charlie"); XCTAssertEqual(text(from, "job/a.txt"), "alpha"); XCTAssertTrue(i.passed)
        XCTAssertEqual(tree(parcels).filter { !$0.contains("/") }, ["Job.cargora"], "no working folder is left behind")
    }
    func testKeyLikeFilesAreSkippedAndNamed() throws {
        let keys = [".env", ".env.local", "id_rsa", "id_ed25519", "id_ed25519.pub", "Studio-id_ed25519", "server.pem", "cert.p12", "cert.PFX", "app.p8", "tls.key", ".netrc", ".npmrc", "credentials", "vault.kdbx", "authorized_keys"]
        for k in keys { try write(from, "job/" + k, "made-up") }
        try write(from, "job/plain-looking.txt", "-----BEGIN " + "OPENSSH PRIVATE KEY-----\nmade-up"); try write(from, "job/ok.txt", "fine"); try write(from, "job/.hidden-note", "fine")
        let g = Gathered.scan([from.appendingPathComponent("job")])
        XCTAssertEqual(Set(g.items.map(\.path)), ["job/ok.txt", "job/.hidden-note"]); XCTAssertEqual(Set(g.skipped.map(\.path)), Set((keys + ["plain-looking.txt"]).map { "job/" + $0 })); XCTAssertTrue(g.skipped.allSatisfy { !$0.reason.isEmpty && $0.optional })
        let i = try Packer.pack(Order(name: "x", items: g.items), into: parcels); XCTAssertFalse(tree(i.url).contains { $0.contains("id_") || $0.contains(".env") || $0.contains("pem") })
        XCTAssertFalse(String(decoding: try Data(contentsOf: i.url.appendingPathComponent("manifest.json")), as: UTF8.self).contains("server.pem"), "a parcel does not tell the receiver what was skipped")
    }
    func testAKeyLikeFileGoesInOnlyWhenAllowedByHand() throws {
        let k = try write(from, "job/id_card.png", "a picture"); try write(from, "job/id_rsa", "x")
        XCTAssertEqual(Gathered.scan([from.appendingPathComponent("job")], include: [k.path]).items.map(\.path), ["job/id_card.png"])
    }
    func testPrivateKeyFoldersAreNeverOpened() throws {
        try write(from, "home/.ssh/config", "x"); try write(from, "home/.gnupg/ring", "x"); try write(from, "home/ok.txt", "x")
        let g = Gathered.scan([from.appendingPathComponent("home")]); XCTAssertEqual(g.items.map(\.path), ["home/ok.txt"]); XCTAssertEqual(g.skipped.map(\.optional), [false, false]); XCTAssertFalse(g.skipped.contains { $0.path.contains("config") })
        XCTAssertEqual(Gathered.scan([from.appendingPathComponent("home/.ssh/config")]).items, []); XCTAssertEqual(Gathered.scan([from.appendingPathComponent("home/.ssh")], include: [from.path + "/home/.ssh"]).items, [])
    }
    func testKeynoteFilesAreNotKeys() { XCTAssertNil(KeyNames.reason("Talk.key", start: Data([0x50, 0x4b, 3, 4]))); XCTAssertNotNil(KeyNames.reason("tls.key", start: Data("abc".utf8))) }
    func testLinksAndFinderFilesAreLeftOut() throws {
        try write(from, "job/real.txt", "x"); try write(from, "job/.DS_Store", "x"); try write(from, "job/._real.txt", "x"); try write(dir, "secret.txt", "s"); try fm.createSymbolicLink(at: from.appendingPathComponent("job/link.txt"), withDestinationURL: dir.appendingPathComponent("secret.txt")); try fm.createSymbolicLink(at: from.appendingPathComponent("job/folder"), withDestinationURL: dir)
        let g = Gathered.scan([from.appendingPathComponent("job")]); XCTAssertEqual(g.items.map(\.path), ["job/real.txt"]); XCTAssertEqual(g.skipped.count, 3); XCTAssertTrue(g.skipped.allSatisfy { !$0.optional })
    }
    func testSameNamesFromTwoPlacesBothGoIn() throws {
        let a = try write(from, "one/x.txt", "1"), b = try write(from, "two/X.txt", "2"); let g = Gathered.scan([a, b]); XCTAssertEqual(g.items.map(\.path), ["x.txt", "X 2.txt"]); XCTAssertTrue(try Packer.pack(Order(name: "n", items: g.items), into: parcels).manifest.files.count == 2)
    }
    func testANameInUseGetsANumber() throws {
        let f = try write(from, "a.txt", "1"), g = Gathered.scan([f]).items
        let a = try Packer.pack(Order(name: "Week/1", items: g), into: parcels), b = try Packer.pack(Order(name: "Week/1", items: g), into: parcels); XCTAssertEqual([a, b].map(\.url.lastPathComponent), ["Week-1.cargora", "Week-1 2.cargora"])
        XCTAssertEqual(try Packer.pack(Order(name: "../../x", items: g), into: parcels).url.deletingLastPathComponent().path, parcels.path)
    }
    func testNoteAndRouteTravel() throws {
        let f = try write(from, "a.txt", "1"), i = try Packer.pack(Order(name: "n", note: "Two\nlines “as typed”", from: "Studio", to: "Workshop", items: Gathered.scan([f]).items), into: parcels); let m = try Inspector.inspect(i.url).manifest
        XCTAssertEqual(m.note, "Two\nlines “as typed”"); XCTAssertEqual(m.from, "Studio"); XCTAssertEqual(m.to, "Workshop")
    }
    func testStoppingLeavesNothingBehind() throws {
        let f = try write(from, "a.txt", "1"), m = Meter(); m.stop(); XCTAssertThrowsError(try Packer.pack(Order(name: "n", items: Gathered.scan([f]).items), into: parcels, m)) { XCTAssertTrue($0 is CancellationError) }; XCTAssertEqual(tree(parcels), [])
    }
    func testEmptyAndLargeFiles() throws {
        try write(from, "job/empty", ""); let big = Demo.noise(3_500_001, 5); try big.write(to: from.appendingPathComponent("job/big.bin")); let i = try Inspector.inspect(Packer.pack(Order(name: "n", items: Gathered.scan([from.appendingPathComponent("job")]).items), into: parcels).url)
        XCTAssertTrue(i.passed); XCTAssertEqual(i.manifest.files.first { $0.path == "job/big.bin" }?.sha256, Disk.sha(big)); XCTAssertEqual(i.manifest.files.first { $0.path == "job/empty" }?.sha256, "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
    }
}
