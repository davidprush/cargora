// Starts Cargora: one window, one set of saved data.
import SwiftUI
import AppKit
import CargoraCore
import CargoraUI

final class Delegate: NSObject, NSApplicationDelegate {
    @MainActor static var model: AppModel?
    @MainActor func applicationWillFinishLaunching(_ n: Notification) { Delegate.model?.followAppearance() }
    func applicationDidFinishLaunching(_ n: Notification) { NSApp.setActivationPolicy(.regular); NSApp.activate() }
    @MainActor func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { true }
    /// A parcel opened from Finder is checked. Other files dropped on the Dock icon are listed for packing.
    @MainActor func application(_ a: NSApplication, open urls: [URL]) { Delegate.model?.take(urls) }
    /// Quitting stops a running job first, so a placement is put back instead of being left half done.
    @MainActor func applicationShouldTerminate(_ a: NSApplication) -> NSApplication.TerminateReply {
        guard let m = Delegate.model, m.isBusy else { return .terminateNow }
        m.whenIdle = { NSApp.reply(toApplicationShouldTerminate: true) }; m.stop(); return .terminateLater
    }
    @MainActor func applicationWillTerminate(_ n: Notification) { Delegate.model?.finish() }
}
struct CargoraApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) private var delegate
    @StateObject private var model: AppModel
    init() {
        // Names and notes stay exactly as typed, whatever the Mac's keyboard settings say.
        for k in ["NSAutomaticQuoteSubstitutionEnabled", "NSAutomaticDashSubstitutionEnabled", "NSAutomaticTextReplacementEnabled", "NSAutomaticSpellingCorrectionEnabled", "NSAutomaticCapitalizationEnabled", "NSAutomaticPeriodSubstitutionEnabled"] { UserDefaults.standard.set(false, forKey: k) }
        let m = AppModel(store: .standard()); Delegate.model = m; _model = StateObject(wrappedValue: m)
    }
    var body: some Scene {
        Window("Cargora", id: "main") { RootView(model).frame(minWidth: 1200, minHeight: 700).ignoresSafeArea() }
            .windowStyle(.hiddenTitleBar).defaultSize(width: 1400, height: 780)
            .commands { CargoraCommands(model) }
    }
}
CargoraApp.main()
