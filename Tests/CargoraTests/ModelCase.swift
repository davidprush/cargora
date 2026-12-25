import XCTest
@testable import CargoraCore
@testable import CargoraUI

@MainActor class ModelCase: FileCase {
    var time = Date(timeIntervalSince1970: 1_797_000_000)
    var data: URL { dir.appendingPathComponent("store") }
    func model() -> AppModel { AppModel(store: Store(folder: data), now: { [unowned self] in time }) }
    func until(_ what: String, _ f: @escaping @MainActor () -> Bool) async throws { for _ in 0..<1000 { if f() { return }; try await Task.sleep(for: .milliseconds(10)) }; XCTFail("waited too long for \(what)") }
    func idle(_ m: AppModel) async throws { try await until("the job") { m.busy == nil && !m.gathering } }
    func demo() async throws -> AppModel { let m = model(); m.addDemo(); try await idle(m); return m }
    var desk: URL { data.appendingPathComponent("Demo/Desk") }
}
