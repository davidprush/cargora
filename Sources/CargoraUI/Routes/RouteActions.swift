// What the Routes tab can do.
import CargoraCore

extension AppModel {
    func addRoute() {
        do { let r = try routes.add(from, to); from = ""; to = ""; routeProblem = nil; shownRoute = r.id; say("Added \(r.label)") } catch { routeProblem = error.localizedDescription }
    }
    var currentRoute: Route? { routes[shownRoute] ?? routes.routes.first }
    func parcels(on r: Route) -> [Entry] { history.entries.filter { $0.from == r.from && $0.to == r.to && $0.kind != .verified } }
    func removeRoute(_ r: Route) { if route == r.id { route = nil }; routes.remove(r.id); say("Removed \(r.label)") }
    func packFor(_ r: Route) { route = r.id; packed = nil; tab = .pack }
}
