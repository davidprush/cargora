// Labels for where a parcel comes from and goes to. They are words only: Cargora never looks for or contacts anything.
import Foundation

public struct Route: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID, from: String, to: String, demo: Bool
    public var label: String { from + " → " + to }
}

public struct RouteBook: Codable, Equatable, Sendable {
    public private(set) var routes: [Route] = []
    public init() {}
    @discardableResult public mutating func add(_ from: String, _ to: String, demo: Bool = false) throws -> Route {
        let a = Text.line(from, 200), b = Text.line(to, 200)
        guard !a.isEmpty, !b.isEmpty else { throw Refusal("Type a name for both ends.") }
        for s in [a, b] {
            guard s.count <= 40 else { throw Refusal("“\(s.prefix(20))…” is too long. A name can have 40 characters.") }
            guard !Self.looksLikeAddress(s) else { throw Refusal("“\(s)” looks like an address. Type a plain name, such as Studio.") }
        }
        guard !routes.contains(where: { SafePath.key($0.label) == SafePath.key(a + " → " + b) }) else { throw Refusal("That route is already in the list.") }
        guard routes.count < 200 else { throw Refusal("At most 200 routes are kept.") }
        let r = Route(id: UUID(), from: a, to: b, demo: demo); routes.append(r); return r
    }
    public mutating func remove(_ id: UUID) { routes.removeAll { $0.id == id } }
    public mutating func removeDemo() { routes.removeAll(where: \.demo) }
    public subscript(_ id: UUID?) -> Route? { routes.first { $0.id == id } }
    static func looksLikeAddress(_ s: String) -> Bool { s.contains("@") || s.contains("://") || s.contains("::") || s.range(of: #"\b\d{1,3}(\.\d{1,3}){3}\b"#, options: .regularExpression) != nil || s.range(of: #"^\S+\.(local|lan|net|com|org|home)$"#, options: [.regularExpression, .caseInsensitive]) != nil }
}
