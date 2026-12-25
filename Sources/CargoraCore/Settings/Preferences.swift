// The choices on the Settings tab.
import Foundation

public struct Preferences: Codable, Equatable, Sendable {
    public var theme = "system"
    /// Where new parcels go. Nil means the Parcels folder beside Cargora's own data.
    public var parcels: String?
    public init() {}
    public init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); theme = try c.decodeIfPresent(String.self, forKey: .theme) ?? "system"; parcels = try c.decodeIfPresent(String.self, forKey: .parcels) }
}
