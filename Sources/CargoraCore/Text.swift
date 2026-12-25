// Small text helpers shared by the features.
import Foundation

public enum Text {
    public static func size(_ n: Int64) -> String {
        n < 1000 ? count(Int(n), "byte") : n < 1_000_000 ? String(format: "%.1f KB", Double(n) / 1000) : n < 1_000_000_000 ? String(format: "%.1f MB", Double(n) / 1_000_000) : String(format: "%.2f GB", Double(n) / 1_000_000_000)
    }
    /// Simple search: every word must appear, in any order, without regard to case or accents.
    public static func matches(_ q: String, _ fields: String...) -> Bool {
        q.split(whereSeparator: \.isWhitespace).allSatisfy { w in fields.contains { $0.range(of: w, options: [.caseInsensitive, .diacriticInsensitive]) != nil } }
    }
    public static func count(_ n: Int, _ one: String) -> String { "\(n) \(one)\(n == 1 ? "" : "s")" }
    /// One line without control or direction-changing characters, at most `limit` long.
    public static func line(_ s: String, _ limit: Int) -> String {
        String(String(String.UnicodeScalarView(s.unicodeScalars.map { SafePath.isHidden($0) ? " " : $0 })).trimmingCharacters(in: .whitespaces).prefix(limit))
    }
}

/// Something Cargora will not or cannot do, in words for the person using it.
public struct Refusal: LocalizedError, Equatable, Sendable {
    public let text: String
    public init(_ t: String) { text = t }
    public var errorDescription: String? { text }
}
