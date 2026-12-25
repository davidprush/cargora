// Everything the window shows. Each feature adds its own actions in an extension beside its tab.
import SwiftUI
import CargoraCore

public enum Tab: String, CaseIterable, Sendable { case pack, inspect, place, routes, history, settings
    var label: String { rawValue.uppercased() } }

struct Dialog { let title: String, text: String, ok: String; var bad = false; var action: (() -> Void)? }
struct Busy { let title: String, meter: Meter; var fraction = 0.0, shown = false }
struct ParcelRef: Identifiable, Equatable { let url: URL, name: String, files: Int, code: String, created: Date, own: Bool; var id: URL { url } }

@MainActor public final class AppModel: ObservableObject {
    let store: Store, now: () -> Date

    @Published public internal(set) var settings: Preferences { didSet { if settings != oldValue { store.save(.settings, settings) } } }
    @Published public internal(set) var routes: RouteBook { didSet { if routes != oldValue { store.save(.routes, routes) } } }
    @Published public internal(set) var history: History { didSet { if history != oldValue { store.save(.history, history) } } }

    /// Whether macOS is dark. Only the System theme uses it.
    @Published var systemDark = true
    private var watch: NSKeyValueObservation?

    @Published var tab: Tab = .pack
    @Published var dialog: Dialog?
    @Published var said: String?
    @Published var busy: Busy?
    // The parcel list beside every tab
    @Published var filter = ""
    @Published var parcels: [ParcelRef] = []
    @Published var hasDemo = false
    // Pack
    @Published var picks: [URL] = []
    @Published var include: Set<String> = []
    @Published var leave: Set<String> = []
    @Published var gathered = Gathered()
    @Published var gathering = false
    @Published var name = ""
    @Published var note = ""
    @Published var route: UUID?
    @Published var packed: Inspection?
    var gatherRound = 0
    // Inspect
    @Published var inspection: Inspection?
    @Published var refused: (name: String, why: String)?
    @Published var row: String?
    @Published var onlyProblems = false
    // Place
    @Published var target: URL?
    @Published var plan: Plan?
    @Published var planProblem: String?
    @Published var choices: [String: Decision] = [:]
    @Published var planRow: String?
    // Routes
    @Published var from = ""
    @Published var to = ""
    @Published var shownRoute: UUID?
    @Published var routeProblem: String?
    // History
    @Published var entry: UUID?

    private var hush: Task<Void, Never>?
    /// Called once the current job has stopped, for quitting.
    public var whenIdle: (() -> Void)?

    public init(store: Store, now: @escaping () -> Date = Date.init) {
        self.store = store; self.now = now
        settings = store.load(.settings, or: Preferences()); routes = store.load(.routes, or: RouteBook()); history = store.load(.history, or: History(), check: History.isSound)
        for e in Placer.recovered(store.backups, known: Set(history.entries.compactMap { $0.placement?.id })) { history.add(e) }
        if !store.notes.isEmpty { dialog = Dialog(title: "Some saved data could not be read", text: store.notes.joined(separator: "\n\n"), ok: "OK") }
        store.save(.history, history); refresh()
    }

    var theme: Theme { Theme(saved: settings.theme) }
    var palette: Palette { theme.palette(systemDark: systemDark) }
    /// Starts following the appearance of macOS, and keeps following it while the app is open.
    public func followAppearance() {
        let app = NSApplication.shared; app.appearance = theme.appearance
        watch = app.observe(\.effectiveAppearance, options: [.initial]) { [weak self] _, _ in MainActor.assumeIsolated { self?.readAppearance() } }
    }
    private func readAppearance() { let d = NSApplication.shared.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua; if d != systemDark { systemDark = d } }
    func say(_ s: String) { said = s; hush?.cancel(); hush = Task { try? await Task.sleep(for: .seconds(6)); if !Task.isCancelled { said = nil } } }
    func tell(_ title: String, _ text: String) { dialog = Dialog(title: title, text: text, ok: "OK") }
    func go(_ t: Tab) { tab = t }
    public func finish() { store.flush() }
    public var isBusy: Bool { busy != nil }
    public func stop() { busy?.meter.stop() }

    /// Runs one long job away from the window. Only one runs at a time, and it can be stopped.
    func run<T: Sendable>(_ title: String, _ work: @escaping @Sendable (Meter) throws -> T, failed: ((String) -> Void)? = nil, then: @escaping (T) -> Void) {
        guard busy == nil else { return }
        let meter = Meter(); busy = Busy(title: title, meter: meter)
        let watch = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            while !Task.isCancelled { guard let self, self.busy != nil else { return }; self.busy?.shown = true; self.busy?.fraction = meter.fraction; try? await Task.sleep(for: .milliseconds(100)) }
        }
        Task {
            let r = await Task.detached(priority: .userInitiated) { Result { try work(meter) } }.value
            watch.cancel(); busy = nil
            switch r {
            case .success(let v): then(v)
            case .failure(let e) where e is CancellationError: say("Stopped. Nothing was changed.")
            case .failure(let e): if let failed { failed(e.localizedDescription) } else { tell(title + " did not finish", e.localizedDescription) }
            }
            if busy == nil { whenIdle?(); whenIdle = nil }
        }
    }

    // MARK: the parcel list
    var parcelFolder: URL { settings.parcels.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? store.parcels }
    /// Lists parcels in Cargora's folders, and ones opened from elsewhere that are still there.
    func refresh() {
        let fm = FileManager.default; var seen = Set<String>(), out: [ParcelRef] = []
        func take(_ u: URL, own: Bool) {
            let u = u.resolvingSymlinksInPath()
            guard u.pathExtension.lowercased() == Manifest.ending, seen.insert(u.path).inserted, let i = try? Inspector.inspect(u, content: false) else { return }
            out.append(ParcelRef(url: u, name: i.manifest.name, files: i.manifest.files.count, code: i.code, created: i.manifest.created, own: own))
        }
        for f in Set([parcelFolder, store.parcels, store.demo.appendingPathComponent("Parcels")]) { for u in ((try? fm.contentsOfDirectory(at: f, includingPropertiesForKeys: nil)) ?? []).prefix(500) { take(u, own: true) } }
        for p in Set(history.entries.prefix(200).map(\.path)) { take(URL(fileURLWithPath: p, isDirectory: true), own: false) }
        hasDemo = routes.routes.contains(where: \.demo) || fm.fileExists(atPath: store.demo.path)
        parcels = out.sorted { $0.created > $1.created }
    }
    /// The last known result for a parcel: nil when it has not been checked here.
    func lastCheck(_ r: ParcelRef) -> Bool? { if let i = inspection, i.url == r.url { return i.passed }; return history.entries.first { $0.kind == .verified && $0.path == r.url.path && $0.code == r.code }?.passed }

    func packedHere(_ r: ParcelRef) -> Bool { history.entries.contains { $0.kind == .packed && $0.code == r.code } }

    /// Files given to the window or the Dock icon: a parcel is opened, a folder on the Place tab is a destination, anything else is packed.
    @discardableResult public func take(_ urls: [URL]) -> Bool {
        let files = urls.filter(\.isFileURL); guard !files.isEmpty else { return false }
        if let p = files.first(where: { $0.pathExtension.lowercased() == Manifest.ending }) { open(p); return true }
        if tab == .place, inspection?.passed == true, files.count == 1, files[0].hasDirectoryPath { setTarget(files[0]); return true }
        addPicks(files); return true
    }
}

/// Short times for lists: today's as a time, older ones as a date.
func clock(_ d: Date, _ now: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = Calendar.current.isDate(d, inSameDayAs: now) ? "h:mm a" : "MMM d"; return f.string(from: d)
}
/// A date with its time, or with its year when that is not this year.
func stamp(_ d: Date, _ now: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = Calendar.current.isDate(d, equalTo: now, toGranularity: .year) ? "MMM d, h:mm a" : "MMM d, yyyy"; return f.string(from: d) }
func fullDate(_ d: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "MMM d, yyyy 'at' h:mm a"; return f.string(from: d) }
/// A path with the home folder shortened, for reading only.
func shortPath(_ p: String) -> String {
    #if DEBUG
    if let s = PathStandIn.scratch, p.hasPrefix(s) { return "~/Library/Application Support/Cargora" + p.dropFirst(s.count) }
    #endif
    return (p as NSString).abbreviatingWithTildeInPath
}
#if DEBUG
/// The window tests keep their data in a scratch folder. Their pictures show the path the app itself would use.
enum PathStandIn { nonisolated(unsafe) static var scratch: String? }
#endif
