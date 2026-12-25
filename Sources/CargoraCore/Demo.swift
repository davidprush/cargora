// Made-up files, and real parcels made from them, all inside Cargora's own data folder.
import Foundation

public struct Demo: Sendable {
    public let entries: [Entry], routes: [(from: String, to: String)], outgoing: URL, desk: URL, ready: URL

    static func noise(_ n: Int, _ seed: UInt64) -> Data {
        var x = seed | 1, d = Data(capacity: n + 8)
        while d.count < n { x ^= x << 13; x ^= x >> 7; x ^= x << 17; withUnsafeBytes(of: x.littleEndian) { d.append(contentsOf: $0) } }
        return d.prefix(n)
    }
    public static func build(in home: URL, backups: URL, now: Date = Date()) throws -> Demo {
        let fm = FileManager.default; try? fm.removeItem(at: home); try Disk.privateFolder(home)
        let out = home.appendingPathComponent("Outgoing"), desk = home.appendingPathComponent("Desk"), parcels = home.appendingPathComponent("Parcels")
        func write(_ u: URL, _ p: String, _ d: Data) throws { let age: TimeInterval = u == desk ? 9 * 86_400 : 9_000, f = u.appendingPathComponent(p); try fm.createDirectory(at: f.deletingLastPathComponent(), withIntermediateDirectories: true); try d.write(to: f); try fm.setAttributes([.modificationDate: now - age], ofItemAtPath: f.path) }
        func write(_ u: URL, _ p: String, _ s: String) throws { try write(u, p, Data(s.utf8)) }
        let image = noise(1_340_000, 7), log = "Compiling Harbour\nLinking Harbour\nBuild complete, 0 warnings\n48 tests passed\n"
        try write(out, "Harbour release/Harbour-1.4.dmg", image)
        try write(out, "Harbour release/Harbour-1.4.dmg.sha256", Disk.sha(image) + "  Harbour-1.4.dmg\n")
        try write(out, "Harbour release/Release notes.md", "# Harbour 1.4\n\n- The tide table opens on today.\n- Boat names can be sorted.\n- Fixed the blue label on the spare drive.\n")
        try write(out, "Harbour release/build.log", log)
        try write(out, "Harbour release/Screens/harbour-table.png", noise(212_000, 11)); try write(out, "Harbour release/Screens/harbour-boats.png", noise(187_500, 13))
        try write(out, "Harbour release/.env", "DEMO_VALUE=made-up\n"); try write(out, "Harbour release/signing/harbour-demo.pem", "A made-up stand-in. There is no key here.\n")
        for (n, s) in [("kiln-01.jpg", 341_000), ("kiln-02.jpg", 298_400), ("kiln-03.jpg", 355_900)] { try write(out, "Kiln photos/" + n, noise(s, UInt64(s))) }
        try write(out, "Kiln photos/Firing schedule.csv", "step,hours,degrees\nwarm,2,150\nclimb,5,980\nhold,1,1060\ncool,9,60\n")
        try write(out, "Lantern notes/Order list.md", "- 12 brass hooks\n- 3 m of cord\n"); try write(out, "Lantern notes/Wiring plan.txt", "Lamp A to switch 1. Lamp B to switch 2.\n"); try write(out, "Lantern notes/Budget.csv", "item,cost\nhooks,18\ncord,9\n")
        try write(out, "Lantern notes/lamp-front.jpg", noise(143_000, 17)); try write(out, "Lantern notes/lamp-side.jpg", noise(151_200, 19))
        // Older copies already on the receiving side.
        try write(desk, "Harbour release/Release notes.md", "# Harbour 1.3\n\n- First version of the tide table.\n"); try write(desk, "Harbour release/build.log", log)
        try write(desk, "Kiln photos/Firing schedule.csv", "step,hours,degrees\nwarm,2,150\nclimb,6,940\n")

        var entries: [Entry] = []
        func pack(_ n: String, _ note: String, _ a: String, _ b: String, _ ago: TimeInterval) throws -> Inspection {
            let i = try Packer.pack(Order(name: n, note: note, from: a, to: b, items: Gathered.scan([out.appendingPathComponent(n)]).items), into: parcels, now: now - ago); entries.append(Entry(.packed, i, at: now - ago)); return i
        }
        let harbour = try pack("Harbour release", "Install the disk image last. The two screenshots are for the notes page.", "Studio", "Workshop", 1500)
        let kiln = try pack("Kiln photos", "Three photos and the corrected schedule.", "Workshop", "Front desk", 7200)
        let lantern = try pack("Lantern notes", "", "Studio", "Archive shelf", 5400).url
        // This one is damaged on purpose: one file changed, one lost, one slipped in.
        let files = lantern.appendingPathComponent("Files/Lantern notes")
        try write(files, "Budget.csv", "item,cost\nhooks,81\ncord,9\n"); try fm.removeItem(at: files.appendingPathComponent("lamp-side.jpg")); try write(files, "read-me-first.txt", "This file was not packed.\n")
        entries.append(Entry(.verified, try Inspector.inspect(lantern), at: now - 4500))
        let ok = try Inspector.inspect(kiln.url); entries.append(Entry(.verified, ok, at: now - 6400))
        let plan = try Plan.make(ok, in: desk); entries.append(try Placer.place(plan, Dictionary(uniqueKeysWithValues: plan.differing.map { ($0.id, .replace) }), backups: backups, now: now - 6300))
        return Demo(entries: entries, routes: [("Studio", "Workshop"), ("Workshop", "Front desk"), ("Studio", "Archive shelf")], outgoing: out.appendingPathComponent("Harbour release"), desk: desk, ready: harbour.url)
    }
}
