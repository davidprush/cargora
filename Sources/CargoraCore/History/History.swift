// The local list of parcels packed, verified and placed.
import Foundation

public struct Entry: Codable, Equatable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable { case packed, verified, placed }
    public let id: UUID, date: Date, kind: Kind, name: String, code: String, from: String, to: String, path: String, files: Int, bytes: Int64, passed: Bool
    public let mismatch: Int, missing: Int, extra: Int
    public var placement: Placement?
    public init(_ k: Kind, _ i: Inspection, at d: Date) {
        id = UUID(); date = d; kind = k; name = i.manifest.name; code = i.code; from = i.manifest.from; to = i.manifest.to; path = i.url.path; files = i.manifest.files.count; bytes = i.manifest.bytes
        passed = k == .packed || i.passed; mismatch = i.count(.mismatch); missing = i.count(.missing); extra = i.count(.extra)
    }
    public var canUndo: Bool { placement != nil && placement!.undone == nil }
    public var route: String { [from, to].filter { !$0.isEmpty }.joined(separator: " → ") }
}

public struct History: Codable, Equatable, Sendable {
    /// Newest first.
    public private(set) var entries: [Entry] = []
    static let most = 2000
    public init() {}
    public mutating func add(_ e: Entry) {
        entries.insert(e, at: entries.firstIndex { $0.date <= e.date } ?? entries.endIndex)
        // Placements that can still be undone are never dropped.
        while entries.count > Self.most, let i = entries.lastIndex(where: { !$0.canUndo }) { entries.remove(at: i) }
    }
    public mutating func update(_ p: Placement) { if let i = entries.firstIndex(where: { $0.placement?.id == p.id }) { entries[i].placement = p } }
    public mutating func remove(where f: (Entry) -> Bool) { entries.removeAll(where: f) }
    public subscript(_ id: UUID?) -> Entry? { entries.first { $0.id == id } }
    public var undoable: Int { entries.count(where: \.canUndo) }
    var isSound: Bool { entries.allSatisfy { e in e.placement.map { p in p.items.allSatisfy { SafePath.problem($0.path) == nil } && p.made.allSatisfy { SafePath.problem($0) == nil } } ?? true } }
    public static func isSound(_ h: History) -> Bool { h.isSound }
}
