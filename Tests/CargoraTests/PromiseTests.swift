// The promises in the README, checked against the source: no commands, no network, no keys, no clipboard, no menu-bar item.
import XCTest

final class PromiseTests: XCTestCase {
    func sources() throws -> [(name: String, text: String)] {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources")
        return try FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)!.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }.map { ($0.lastPathComponent, try String(contentsOf: $0, encoding: .utf8)) }
    }
    func none(of never: [String]) throws { let f = try sources(); XCTAssertGreaterThan(f.count, 25); for (n, s) in f { for x in never { XCTAssertFalse(s.contains(x), "\(n) uses \(x)") } } }
    func testNothingIsRunOrOpened() throws { try none(of: ["Process()", "Process.run", "NSTask", "posix_spawn", "popen(", "system(\"", "fork(", "execv", "dlopen", "NSAppleScript", "osascript", "NSUserAppleScriptTask", "NSWorkspace.shared.open", "openApplication", "/bin/", "openURL"]) }
    func testNothingConnects() throws { try none(of: ["URLSession", "URLRequest", "import Network", "NWConnection", "NWListener", "NWBrowser", "NetService", "CFSocket", "socket(", "connect(", "getaddrinfo", "gethostby", "MultipeerConnectivity", "NSSharingService", "WebKit", "http://", "https://"]) }
    func testNoClipboardKeysOrMenuBarItem() throws {
        try none(of: ["NSPasteboard.general", "NSPasteboard(", "SecItem", "SecKey", "NSStatusItem", "NSStatusBar", "MenuBarExtra", "CGEvent", "NSHomeDirectory", "homeDirectory"])
        for (n, s) in try sources() where n != "KeyNames.swift" { XCTAssertFalse(s.contains(".ssh"), "\(n) names an SSH folder") }   // only the list of folders to stay out of
    }
}
