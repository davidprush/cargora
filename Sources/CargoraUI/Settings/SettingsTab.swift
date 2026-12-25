// Theme, where parcels are kept, and what stays on this Mac.
import SwiftUI
import CargoraCore

struct SettingsTab: View {
    @Environment(\.pal) private var p
    @ObservedObject var m: AppModel
    var body: some View { Flex.across { Flex { theme.flex(1); place.flex(1) }.flex(1); Flex { promises.flex(1); demo.flex(1) }.flex(1) } }
    var theme: some View {
        Panel("APPEARANCE", "WHOLE WINDOW") {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) { ForEach(Theme.allCases, id: \.self) { t in Choice(t.name, m.theme == t, round: true) { m.setTheme(t) } }; Spacer(minLength: 0) }.frame(width: 150)
                sample
            }
        }
    }
    var sample: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) { Lead(); Text("SAMPLE CARD").font(.mono(11, .semibold)).foregroundStyle(p.tx).lineLimit(1) }
            HStack(spacing: 6) { ForEach(Array([p.ac, p.gn, p.am, p.rd, p.pu].enumerated()), id: \.offset) { Capsule().fill($1).frame(height: 7) } }
            Text(m.theme == .system ? "Follows macOS" : "Text on this theme").font(.ui(12.5)).foregroundStyle(p.t2).lineLimit(1); Spacer(minLength: 0)
        }.padding(11).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(p.card).clipShape(RoundedRectangle(cornerRadius: p.mac ? 8 : 0, style: .continuous)).overlay(RoundedRectangle(cornerRadius: p.mac ? 8 : 0, style: .continuous).strokeBorder(p.bd, lineWidth: p.hairline)).hud(p)
    }
    var place: some View {
        Panel("WHERE PARCELS ARE KEPT", m.settings.parcels == nil ? "CARGORA'S OWN FOLDER" : "YOUR FOLDER") {
            VStack(alignment: .leading, spacing: 10) {
                PathText(shortPath(m.parcelFolder.path)).padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 32, alignment: .leading).boxed(p)
                HStack(spacing: 8) { Btn("Choose folder…") { m.chooseParcelFolder() }; if m.settings.parcels != nil { Btn("Use Cargora's folder") { m.setParcelFolder(nil) } }; Btn("Show in Finder") { m.showParcels() }; Spacer(minLength: 0) }
                Para("New parcels go here. Parcels you already have are not moved. Delete a parcel in Finder when you no longer need it.")
                Spacer(minLength: 0)
            }
        }
    }
    var promises: some View {
        Panel("WHAT CARGORA NEVER DOES", "PRIVACY") {
            VStack(alignment: .leading, spacing: 10) {
                DotLine(.good, "Connect to a network or another Mac"); DotLine(.good, "Run or open a file you pack or place"); DotLine(.good, "Read SSH keys, or folders that hold them"); DotLine(.good, "Replace a file you did not choose to replace"); DotLine(.good, "Read the clipboard"); Spacer(minLength: 0)
            }
        }
    }
    var demo: some View {
        Panel("DEMO DATA", m.hasDemo ? "IN USE" : "OFF") {
            VStack(alignment: .leading, spacing: 10) {
                Para(m.hasDemo ? "Three made-up parcels, three routes and a small desk folder are in Cargora's own data. One parcel is damaged on purpose. Removing them leaves your own parcels alone." : "Adds made-up files, three parcels and three routes inside Cargora's own data, so you can try every tab. One parcel is damaged on purpose.")
                HStack(spacing: 8) { if m.hasDemo { Btn("Remove demo data") { m.removeDemo() }; Btn("Show demo folder") { m.show(m.store.demo) } } else { Btn("Add demo data", .primary) { m.addDemo() } }; Spacer(minLength: 0) }
                Spacer(minLength: 0)
            }
        }
    }
}
