// The menu bar.
import SwiftUI
import CargoraCore

public struct CargoraCommands: Commands {
    @ObservedObject var m: AppModel
    public init(_ m: AppModel) { self.m = m }
    public var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Add Files to Pack…") { m.go(.pack); m.choosePicks() }.keyboardShortcut("n")
            Button("Open Parcel…") { m.chooseParcel() }.keyboardShortcut("o")
        }
        CommandGroup(replacing: .appSettings) { Button("Settings…") { m.go(.settings) }.keyboardShortcut(",") }
        CommandMenu("Parcel") {
            Button("Pack Parcel") { m.packNow() }.keyboardShortcut("p", modifiers: [.command, .shift]).disabled(!m.canPack || m.tab != .pack)
            Button("Check Again") { if let i = m.inspection { m.open(i.url) } }.keyboardShortcut("r").disabled(m.inspection == nil)
            Divider()
            Button("Choose Folder to Place In…") { m.go(.place); m.chooseTarget() }.disabled(m.inspection?.passed != true)
        }
        CommandMenu("Go") { ForEach(Array(Tab.allCases.enumerated()), id: \.offset) { i, t in Button(t.rawValue.capitalized) { m.go(t) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)"))) } }
        CommandGroup(replacing: .help) {}
    }
}
