// Checksums and short facts, laid out the same way on every tab.
import SwiftUI
import CargoraCore

/// A whole SHA-256 on two lines, in groups of eight that are easy to compare by eye.
struct Sum: View {
    @Environment(\.pal) private var p
    let title: String, sha: String?, tone: Tone, none: String
    init(_ title: String, _ sha: String?, _ tone: Tone = .text, none: String = "none") { self.title = title; self.sha = sha; self.tone = tone; self.none = none }
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Caption(title)
            Text(sha.map(Sum.grouped) ?? none).font(.code(12.5)).foregroundStyle(p.tone(sha == nil ? .muted : tone)).lineSpacing(4).lineLimit(2).minimumScaleFactor(0.8).textSelection(.enabled)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading).padding(.horizontal, 10).padding(.vertical, 6).boxed(p)
        }.accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityValue(sha ?? none)
    }
    static func grouped(_ s: String) -> String {
        let c = Array(s), g = stride(from: 0, to: c.count, by: 8).map { String(c[$0..<min($0 + 8, c.count)]) }
        return g.prefix(4).joined(separator: " ") + (g.count > 4 ? "\n" + g.dropFirst(4).joined(separator: " ") : "")
    }
}
struct Fact: View {
    @Environment(\.pal) private var p
    let name: String, value: String, tone: Tone
    init(_ n: String, _ v: String, _ t: Tone = .text) { name = n; value = v; tone = t }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) { Note(name, .muted).frame(width: 86, alignment: .leading); Text(value).font(.ui(13.4)).foregroundStyle(p.tone(tone)).lineLimit(1).truncationMode(.middle).help(value); Spacer(minLength: 0) }
    }
}
/// A path that shows its end when it is too long, because the file's name is there.
struct PathText: View {
    @Environment(\.pal) private var p
    let path: String, tone: Tone
    init(_ s: String, _ t: Tone = .text) { path = s; tone = t }
    var body: some View { Text(path).font(.mono(12.5)).foregroundStyle(p.tone(tone)).lineLimit(1).truncationMode(.head).help(path) }
}
extension Verdict { var tone: Tone { switch self { case .pass: .good; case .mismatch: .bad; case .missing: .warn; case .extra: .plum } }; var label: String { rawValue.uppercased() } }
