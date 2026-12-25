// A scratch folder for every test, and helpers for making files, parcels and plans in it.
import XCTest
@testable import CargoraCore
@testable import CargoraUI

class FileCase: XCTestCase {
    nonisolated(unsafe) var dir = URL(fileURLWithPath: "/")
    var fm: FileManager { .default }
    var from: URL { dir.appendingPathComponent("from") }
    var to: URL { dir.appendingPathComponent("to") }
    var parcels: URL { dir.appendingPathComponent("parcels") }
    var backups: URL { dir.appendingPathComponent("backups") }
    override func setUpWithError() throws {
        // CARGORA_TEST_DISK names a mounted test disk of another format, to try the same rules there.
        let base = ProcessInfo.processInfo.environment["CARGORA_TEST_DISK"].map { URL(fileURLWithPath: $0) } ?? fm.temporaryDirectory
        dir = base.resolvingSymlinksInPath().appendingPathComponent("cargora-test-" + UUID().uuidString)
        for u in [from, to] { try fm.createDirectory(at: u, withIntermediateDirectories: true) }
    }
    override func tearDown() { try? fm.removeItem(at: dir) }

    @discardableResult func write(_ u: URL, _ p: String, _ s: String) throws -> URL { let f = u.appendingPathComponent(p); try fm.createDirectory(at: f.deletingLastPathComponent(), withIntermediateDirectories: true); try s.write(to: f, atomically: false, encoding: .utf8); return f }
    func text(_ u: URL, _ p: String) -> String? { try? String(contentsOf: u.appendingPathComponent(p), encoding: .utf8) }
    /// Every file and folder below a folder, hidden ones too.
    func tree(_ u: URL) -> [String] { (fm.enumerator(atPath: u.path)?.allObjects as? [String] ?? []).sorted() }
    /// A parcel of job/a.txt, job/b.txt and job/sub/c.txt.
    func sample() throws -> Inspection {
        try write(from, "job/a.txt", "alpha"); try write(from, "job/b.txt", "bravo"); try write(from, "job/sub/c.txt", "charlie")
        return try Inspector.inspect(Packer.pack(Order(name: "Job", items: Gathered.scan([from.appendingPathComponent("job")]).items), into: parcels).url)
    }
    func inside(_ i: Inspection, _ p: String) -> URL { i.url.appendingPathComponent("Files/" + p) }
    /// Rewrites a parcel's manifest as someone tampering with it would.
    func tamper(_ i: Inspection, _ f: (inout [String: Any]) -> Void) throws {
        let u = i.url.appendingPathComponent("manifest.json"); var j = try JSONSerialization.jsonObject(with: Data(contentsOf: u)) as! [String: Any]; f(&j); try JSONSerialization.data(withJSONObject: j).write(to: u)
    }
    func refusal(_ f: () throws -> Void) -> String { do { try f(); XCTFail("was not refused"); return "" } catch { return error.localizedDescription } }
    func mark(_ u: URL, _ s: String) { let d = Array(s.utf8); XCTAssertEqual(setxattr(u.path, "com.apple.quarantine", d, d.count, 0, 0), 0) }
    func mark(_ u: URL) -> String? { var b = [UInt8](repeating: 0, count: 200); let n = getxattr(u.path, "com.apple.quarantine", &b, 200, 0, 0); return n > 0 ? String(decoding: b.prefix(n), as: UTF8.self) : nil }
}
