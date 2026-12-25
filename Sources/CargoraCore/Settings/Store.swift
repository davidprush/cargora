// Saved data: a few JSON files in one folder that only this user can read.
import Foundation

public final class Store: @unchecked Sendable {
    public enum File: String, CaseIterable, Sendable { case settings, routes, history }
    public let folder: URL
    private let queue = DispatchQueue(label: "cargora.store"), lock = NSLock()
    private var locked: Set<File> = [], failure: String?
    public private(set) var notes: [String] = []   // written only while loading, before the window opens

    public init(folder: URL) { self.folder = folder }
    /// ~/Library/Application Support/Cargora, or CARGORA_STORE for tests and checks.
    public static func standard(_ env: [String: String] = ProcessInfo.processInfo.environment) -> Store {
        if let p = env["CARGORA_STORE"], !p.isEmpty { return Store(folder: URL(fileURLWithPath: p, isDirectory: true)) }
        return Store(folder: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Cargora", isDirectory: true))
    }
    public func url(_ f: File) -> URL { folder.appendingPathComponent(f.rawValue + ".json") }

    /// A file that cannot be read is set aside under a new name, never overwritten.
    public func load<T: Codable>(_ f: File, or fresh: T, check: (T) -> Bool = { _ in true }) -> T {
        let u = url(f)
        guard FileManager.default.fileExists(atPath: u.path) else { return fresh }
        if let d = try? Data(contentsOf: u), let v = try? JSONDecoder().decode(T.self, from: d), check(v) { return v }
        let aside = folder.appendingPathComponent("\(f.rawValue)-damaged-\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(4)).json")
        do { try FileManager.default.moveItem(at: u, to: aside); notes.append("\(f.rawValue).json could not be read. It was kept as \(aside.lastPathComponent), and that part starts again.") }
        catch { lock.withLock { _ = locked.insert(f) }; notes.append("\(f.rawValue).json could not be read or moved, so changes to that part are not being saved.") }
        return fresh
    }
    public func save<T: Codable & Sendable>(_ f: File, _ v: T) {
        queue.async { [self] in
            guard !lock.withLock({ locked.contains(f) }) else { return }
            do {
                let fm = FileManager.default
                try fm.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
                let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]
                let tmp = folder.appendingPathComponent(".\(f.rawValue).tmp"), d = try e.encode(v)
                // Written with private permissions from the start, then swapped into place in one step.
                try? fm.removeItem(at: tmp)
                guard fm.createFile(atPath: tmp.path, contents: d, attributes: [.posixPermissions: 0o600]), rename(tmp.path, url(f).path) == 0 else { throw CocoaError(.fileWriteUnknown) }
                lock.withLock { failure = nil }
            } catch { lock.withLock { failure = "Changes could not be saved to \(folder.path). \(error.localizedDescription)" } }
        }
    }
    public var parcels: URL { folder.appendingPathComponent("Parcels", isDirectory: true) }
    public var backups: URL { folder.appendingPathComponent("Backups", isDirectory: true) }
    public var demo: URL { folder.appendingPathComponent("Demo", isDirectory: true) }
    public func flush() { queue.sync {} }
    public var problem: String? { lock.withLock { failure } }
}
