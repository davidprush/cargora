// The record of one placement, which is what makes it possible to undo.
import Foundation

public struct Placement: Codable, Equatable, Sendable {
    /// `old` is the checksum of the file that was replaced. Its backup is stored under the item's number.
    public struct Item: Codable, Equatable, Sendable { public let path: String, sha256: String, old: String? }
    public let id: UUID, folder: String, items: [Item], made: [String]
    public var kept: Int, finished = false, undone: Date? = nil, left: [String] = []
    public var added: Int { items.count { $0.old == nil } }
    public var replaced: Int { items.count { $0.old != nil } }
    var tag: String { String(id.uuidString.prefix(8)).lowercased() }
}
