// Files and folders, reached step by step from an open folder. Links are never followed, so nothing can lead out of it.
import Foundation
import CryptoKit
import Darwin

/// How far a long job is, and whether it was asked to stop.
public final class Meter: @unchecked Sendable {
    private let lock = NSLock()
    private var total: Int64 = 0, done: Int64 = 0, stopped = false
    public init() {}
    func expect(_ n: Int64) { lock.withLock { if total == 0 { total = n } } }   // the first estimate stands
    func add(_ n: Int) throws { if lock.withLock({ done += Int64(n); return stopped }) { throw CancellationError() } }
    public func stop() { lock.withLock { stopped = true } }
    public var fraction: Double { lock.withLock { total > 0 ? min(1, Double(done) / Double(total)) : 0 } }
}

struct DiskError: LocalizedError {
    let code: Int32, what: String
    init(_ what: String, _ code: Int32 = errno) { self.code = code; self.what = what }
    var errorDescription: String? { "\(what): \(String(cString: strerror(code)))." }
}

public struct Info: Sendable {
    enum Kind { case file, folder, link, other }
    let kind: Kind, size: Int64, mode: mode_t, modified: Date, elsewhere: Bool
    init(_ s: stat) {
        kind = switch s.st_mode & S_IFMT { case S_IFREG: .file; case S_IFDIR: .folder; case S_IFLNK: .link; default: .other }
        size = Int64(s.st_size); mode = s.st_mode & 0o7777
        modified = Date(timeIntervalSince1970: Double(s.st_mtimespec.tv_sec))
        elsewhere = s.st_flags & 0x4000_0000 != 0   // SF_DATALESS: a cloud file whose contents are not on this Mac
    }
    var runs: Bool { mode & 0o111 != 0 }
}

final class OpenFile {
    let fd: Int32, name: String
    init(_ fd: Int32, _ name: String) { self.fd = fd; self.name = name }
    deinit { close(fd) }
    func info() throws -> Info { var s = stat(); guard fstat(fd, &s) == 0 else { throw DiskError("\(name) could not be read") }; return Info(s) }
    func start(_ most: Int) -> Data { var b = [UInt8](repeating: 0, count: most); let n = pread(fd, &b, most, 0); return Data(b.prefix(max(0, n))) }

    /// Reads to the end, giving the SHA-256 and length of exactly the bytes read. With `into`, the same bytes are written there.
    func sum(into out: OpenFile? = nil, _ meter: Meter) throws -> (sha: String, size: Int64) {
        guard lseek(fd, 0, SEEK_SET) == 0 else { throw DiskError("\(name) could not be read") }
        let b = UnsafeMutableRawBufferPointer.allocate(byteCount: 1 << 20, alignment: 16); defer { b.deallocate() }
        var h = SHA256(), size: Int64 = 0
        while true {
            let n = Darwin.read(fd, b.baseAddress, b.count)
            if n < 0 { if errno == EINTR { continue }; throw DiskError("\(name) could not be read") }
            if n == 0 { break }
            h.update(bufferPointer: UnsafeRawBufferPointer(rebasing: b[0..<n])); size += Int64(n)
            if let out { try out.write(UnsafeRawBufferPointer(rebasing: b[0..<n])) }
            try meter.add(n)
        }
        return (h.finalize().map { String(format: "%02x", $0) }.joined(), size)
    }
    func write(_ b: UnsafeRawBufferPointer) throws {
        var at = 0
        while at < b.count { let n = Darwin.write(fd, b.baseAddress! + at, b.count - at); if n < 0 { if errno == EINTR { continue }; throw DiskError("\(name) could not be written") }; at += n }
    }
    func write(_ d: Data) throws { try d.withUnsafeBytes { if $0.count > 0 { try write($0) } } }
    func setMode(_ m: mode_t) throws { guard fchmod(fd, m) == 0 else { throw DiskError("\(name) could not be written") } }
    func setModified(_ d: Date) { let t = timespec(tv_sec: Int(d.timeIntervalSince1970), tv_nsec: 0); _ = futimens(fd, [t, t]) }
    func sync() throws { guard fsync(fd) == 0 else { throw DiskError("\(name) could not be written") } }
    /// macOS marks files that came from elsewhere. A copy keeps that mark, so Gatekeeper still checks it.
    var mark: Data? {
        get { let n = fgetxattr(fd, "com.apple.quarantine", nil, 0, 0, 0); guard n > 0 else { return nil }; var b = [UInt8](repeating: 0, count: n); let r = fgetxattr(fd, "com.apple.quarantine", &b, n, 0, 0); return r > 0 ? Data(b.prefix(r)) : nil }
    }
    func setMark(_ d: Data?) throws {
        guard let d else { return }
        let r = d.withUnsafeBytes { fsetxattr(fd, "com.apple.quarantine", $0.baseAddress, $0.count, 0, 0) }
        if r != 0, errno != ENOTSUP { throw DiskError("\(name) could not keep its macOS download mark") }
    }
    /// Everything about the file: contents, dates, permissions and attributes.
    func copyAll(to out: OpenFile) throws { guard lseek(fd, 0, SEEK_SET) == 0, fcopyfile(fd, out.fd, nil, copyfile_flags_t(COPYFILE_ALL)) == 0 else { throw DiskError("\(name) could not be copied") } }
}

final class Dir {
    let fd: Int32
    private init(fd: Int32) { self.fd = fd }
    deinit { close(fd) }
    /// Opens a folder the person chose. Only here may the path itself go through a link.
    convenience init(_ u: URL) throws { let f = open(u.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC); guard f >= 0 else { throw DiskError("\(u.lastPathComponent) could not be opened") }; self.init(fd: f) }

    func info(_ name: String) throws -> Info? {
        var s = stat(); if fstatat(fd, name, &s, AT_SYMLINK_NOFOLLOW) == 0 { return Info(s) }
        if errno == ENOENT { return nil }; throw DiskError("\(name) could not be read")
    }
    func sub(_ name: String) throws -> Dir { let f = openat(fd, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); guard f >= 0 else { throw DiskError("The folder \(name) could not be opened") }; return Dir(fd: f) }
    func make(_ name: String) throws { guard mkdirat(fd, name, 0o755) == 0 else { throw DiskError("The folder \(name) could not be made") } }
    func file(_ name: String) throws -> OpenFile {
        let f = openat(fd, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC); guard f >= 0 else { throw DiskError("\(name) could not be opened") }
        let o = OpenFile(f, name); guard try o.info().kind == .file else { throw DiskError("\(name) is not a plain file", EINVAL) }; return o
    }
    /// A new file. It fails when anything has that name already.
    func create(_ name: String) throws -> OpenFile { let f = openat(fd, name, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600); guard f >= 0 else { throw DiskError("\(name) could not be made") }; return OpenFile(f, name) }
    func names() throws -> [String] {
        let f = openat(fd, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC); guard f >= 0, let d = fdopendir(f) else { throw DiskError("A folder could not be listed") }
        defer { closedir(d) }
        var out: [String] = []; let at = MemoryLayout<dirent>.offset(of: \.d_name)!
        while let e = readdir(d) { let n = String(cString: (UnsafeRawPointer(e) + at).assumingMemoryBound(to: CChar.self)); if n != ".", n != ".." { out.append(n) } }
        return out.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
    /// The folder that holds `path`, and the last name in it.
    func walk(_ path: String) throws -> (Dir, String) {
        if let p = SafePath.problem(path) { throw Refusal("“\(Text.line(path, 80))” cannot be used, because \(p).") }
        let c = path.split(separator: "/").map(String.init); var d = self
        for n in c.dropLast() { d = try d.sub(n) }
        return (d, c.last!)
    }
    /// Moves within this folder. It never replaces anything.
    func move(_ a: String, _ b: String) throws {
        if renameatx_np(fd, a, fd, b, UInt32(RENAME_EXCL)) == 0 { return }
        guard errno == ENOTSUP || errno == EINVAL else { throw DiskError("\(b) could not be put in place") }
        guard try info(b) == nil else { throw DiskError("\(b) could not be put in place", EEXIST) }   // disks without that feature
        guard renameat(fd, a, fd, b) == 0 else { throw DiskError("\(b) could not be put in place") }
    }
    /// Two files trade names in one step, or in three on disks that cannot do it in one.
    func swap(_ a: String, _ b: String) throws {
        if renameatx_np(fd, a, fd, b, UInt32(RENAME_SWAP)) == 0 { return }
        guard errno == ENOTSUP || errno == EINVAL else { throw DiskError("\(b) could not be replaced") }
        let x = a + "-old"; try move(b, x)
        do { try move(a, b) } catch { try move(x, b); throw error }
        try move(x, a)
    }
    func remove(_ name: String) throws { guard unlinkat(fd, name, 0) == 0 || errno == ENOENT else { throw DiskError("\(name) could not be removed") } }
    /// Removes a folder only when it is empty.
    func removeEmpty(_ name: String) { _ = unlinkat(fd, name, AT_REMOVEDIR) }
}

enum Disk {
    static func room(at u: URL, for n: Int64) throws {
        var s = statfs(); guard statfs(u.path, &s) == 0 else { return }
        let free = max(Int64(clamping: s.f_bavail) * Int64(s.f_bsize), (try? u.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage) ?? 0)
        if free < n + 20_000_000 { throw Refusal("There is not enough free space. This needs \(Text.size(n)), and \(Text.size(free)) is free.") }
    }
    static func sha(_ d: Data) -> String { SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined() }
    /// A folder only this user can open.
    static func privateFolder(_ u: URL) throws { try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]) }
    static func isInside(_ u: URL, _ folder: URL) -> Bool { let a = SafePath.key(u.resolvingSymlinksInPath().path), b = SafePath.key(folder.resolvingSymlinksInPath().path); return a == b || a.hasPrefix(b + "/") }
}
