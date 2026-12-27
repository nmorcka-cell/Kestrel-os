//
//  KLinuxEngine.swift
//  Kestrel OS
//
//  Opens KestrelLinux.framework (built from Linux/, on iSH's GPL-3.0 kernel
//  and emulator) at run time and gives it a Swift face. Kestrel OS still opens
//  if the framework is missing; Terminal then says so.
//

import Foundation

struct KLinuxError: LocalizedError {
    let text: String
    var errorDescription: String? { text }
}

/// The C functions of Linux/KestrelLinux.h, looked up once.
final class KLinuxEngine: @unchecked Sendable {
    typealias Progress = @convention(c) (UnsafeMutableRawPointer?, Double) -> Bool
    typealias Ready = @convention(c) (UnsafeMutableRawPointer?) -> Void
    typealias Exited = @convention(c) (UnsafeMutableRawPointer?, Int32) -> Void
    typealias Request = @convention(c) (UnsafePointer<CChar>?) -> Void
    typealias Strings = UnsafePointer<UnsafePointer<CChar>?>

    private typealias PackFn = @convention(c) (UnsafePointer<CChar>, UnsafePointer<CChar>, Progress?, UnsafeMutableRawPointer?, UnsafeMutablePointer<CChar>?, Int) -> Bool
    private typealias BootFn = @convention(c) (UnsafePointer<CChar>, UnsafePointer<CChar>?, UnsafePointer<CChar>?, UnsafePointer<CChar>?) -> Int32
    private typealias NumberFn = @convention(c) () -> Int32
    private typealias FlagFn = @convention(c) () -> Bool
    private typealias VoidFn = @convention(c) () -> Void
    private typealias HandlerFn = @convention(c) (Request?) -> Void
    private typealias WriteFileFn = @convention(c) (UnsafePointer<CChar>, UnsafeRawPointer?, Int, Int32) -> Int32
    private typealias OpenFn = @convention(c) (Strings?, Strings?, UnsafePointer<CChar>?, Int32, Int32, Ready?, Exited?, UnsafeMutableRawPointer?, UnsafeMutablePointer<Int32>?) -> OpaquePointer?
    private typealias ReadFn = @convention(c) (OpaquePointer, UnsafeMutableRawPointer, Int) -> Int
    private typealias WriteFn = @convention(c) (OpaquePointer, UnsafeRawPointer, Int) -> Int
    private typealias ResizeFn = @convention(c) (OpaquePointer, Int32, Int32) -> Void
    private typealias CloseFn = @convention(c) (OpaquePointer) -> Void
    private typealias VersionFn = @convention(c) () -> UnsafePointer<CChar>?

    private let importFn: PackFn
    private let exportFn: PackFn
    private let bootFn: BootFn
    private let runningFn: FlagFn
    private let haltedFn: FlagFn
    private let handlerFn: HandlerFn
    private let writeFileFn: WriteFileFn
    private let dnsFn: VoidFn
    private let openFn: OpenFn
    private let readFn: ReadFn
    private let writeFn: WriteFn
    private let resizeFn: ResizeFn
    private let closeFn: CloseFn
    let version: String

    /// The engine, or why it can't be used.
    static let shared: Result<KLinuxEngine, KLinuxError> = {
        do { return .success(try KLinuxEngine()) }
        catch { return .failure(error as? KLinuxError ?? KLinuxError(text: error.localizedDescription)) }
    }()

    static var frameworkURL: URL {
        Bundle.main.bundleURL.appendingPathComponent("Frameworks/KestrelLinux.framework", isDirectory: true)
    }
    /// Alpine Linux as it ships with Kestrel OS.
    static var bundledSystem: URL { frameworkURL.appendingPathComponent("alpine.tar.gz") }

    private init() throws {
        let path = Self.frameworkURL.appendingPathComponent("KestrelLinux").path
        guard FileManager.default.fileExists(atPath: path) else {
            throw KLinuxError(text: "This copy of Kestrel OS was built without Linux.")
        }
        guard let handle = dlopen(path, RTLD_NOW | RTLD_LOCAL) else {
            throw KLinuxError(text: "The Linux engine couldn't be opened. \(String(cString: dlerror()))")
        }
        func find<T>(_ name: String, _ type: T.Type) throws -> T {
            guard let symbol = dlsym(handle, name) else { throw KLinuxError(text: "The Linux engine is missing \(name).") }
            return unsafeBitCast(symbol, to: type)
        }
        let api = try find("kl_api_version", NumberFn.self)()
        guard api == 1 else { throw KLinuxError(text: "The Linux engine is a different version than Kestrel OS.") }
        importFn = try find("kl_import", PackFn.self)
        exportFn = try find("kl_export", PackFn.self)
        bootFn = try find("kl_boot", BootFn.self)
        runningFn = try find("kl_is_running", FlagFn.self)
        haltedFn = try find("kl_has_halted", FlagFn.self)
        handlerFn = try find("kl_set_request_handler", HandlerFn.self)
        writeFileFn = try find("kl_write_file", WriteFileFn.self)
        dnsFn = try find("kl_refresh_dns", VoidFn.self)
        openFn = try find("kl_session_open", OpenFn.self)
        readFn = try find("kl_session_read", ReadFn.self)
        writeFn = try find("kl_session_write", WriteFn.self)
        resizeFn = try find("kl_session_resize", ResizeFn.self)
        closeFn = try find("kl_session_close", CloseFn.self)
        let text = try find("kl_engine_version", VersionFn.self)()
        version = text.map { String(cString: $0) } ?? "unknown"
    }

    var isRunning: Bool { runningFn() }
    var hasHalted: Bool { haltedFn() }

    // MARK: Setting up

    private final class ProgressBox {
        let report: @Sendable (Double) -> Bool
        init(_ report: @escaping @Sendable (Double) -> Bool) { self.report = report }
    }

    private func pack(_ function: PackFn, _ from: URL, _ to: URL, _ report: @escaping @Sendable (Double) -> Bool) throws {
        let box = ProgressBox(report)
        var message = [CChar](repeating: 0, count: 512)
        let ok = withExtendedLifetime(box) {
            function(from.path, to.path, { context, fraction in
                guard let context else { return true }
                return Unmanaged<ProgressBox>.fromOpaque(context).takeUnretainedValue().report(fraction)
            }, Unmanaged.passUnretained(box).toOpaque(), &message, message.count)
        }
        if !ok { throw KLinuxError(text: String(cString: message)) }
    }

    /// Unpacks a .tar.gz into a new folder. Slow: call it off the main thread.
    func importSystem(_ archive: URL, into folder: URL, progress: @escaping @Sendable (Double) -> Bool) throws {
        try pack(importFn, archive, folder, progress)
    }

    /// Packs a folder into a .tar.gz. Slow: call it off the main thread.
    func exportSystem(_ folder: URL, to archive: URL, progress: @escaping @Sendable (Double) -> Bool) throws {
        try pack(exportFn, folder, archive, progress)
    }

    func boot(_ folder: URL, share: URL, hostname: String) throws {
        // Short, because a socket's path can only be 104 characters.
        let sockets = NSTemporaryDirectory() + "kl"
        let code = bootFn(folder.path, share.path, sockets, hostname)
        if code != 0 { throw KLinuxError(text: "Linux couldn't start (error \(-code)).") }
    }

    func setRequestHandler(_ handler: Request?) { handlerFn(handler) }
    func refreshDNS() { dnsFn() }

    @discardableResult
    func writeFile(_ path: String, _ data: Data, mode: Int32 = 0o644) -> Bool {
        data.withUnsafeBytes { writeFileFn(path, $0.baseAddress, data.count, mode) } == 0
    }

    // MARK: Sessions

    /// One program in one terminal.
    final class Session: @unchecked Sendable {
        private let engine: KLinuxEngine
        private let lock = NSLock()
        private var pointer: OpaquePointer?
        private let callbacks: Callbacks

        final class Callbacks {
            let ready: @Sendable () -> Void
            let exited: @Sendable (Int) -> Void
            init(ready: @escaping @Sendable () -> Void, exited: @escaping @Sendable (Int) -> Void) {
                self.ready = ready
                self.exited = exited
            }
        }

        fileprivate init(engine: KLinuxEngine, pointer: OpaquePointer, callbacks: Callbacks) {
            self.engine = engine
            self.pointer = pointer
            self.callbacks = callbacks
        }

        deinit { close() }

        /// Output that is waiting, at most `limit` bytes of it.
        func read(limit: Int = 65536) -> [UInt8] {
            lock.lock(); defer { lock.unlock() }
            guard let pointer else { return [] }
            return [UInt8](unsafeUninitializedCapacity: limit) { buffer, count in
                count = engine.readFn(pointer, buffer.baseAddress!, limit)
            }
        }

        /// Types into the terminal. Gives back what didn't fit yet.
        func write(_ bytes: ArraySlice<UInt8>) -> ArraySlice<UInt8> {
            lock.lock(); defer { lock.unlock() }
            guard let pointer, !bytes.isEmpty else { return [] }
            let taken = bytes.withUnsafeBufferPointer { engine.writeFn(pointer, $0.baseAddress!, $0.count) }
            return bytes.dropFirst(taken)
        }

        func resize(columns: Int, rows: Int) {
            lock.lock(); defer { lock.unlock() }
            guard let pointer else { return }
            engine.resizeFn(pointer, Int32(columns), Int32(rows))
        }

        func close() {
            lock.lock()
            let old = pointer
            pointer = nil
            lock.unlock()
            if let old { engine.closeFn(old) }
        }
    }

    /// Runs a program. `ready` and `exited` come on any thread.
    func open(_ command: [String], environment: [String: String], folder: String, columns: Int, rows: Int,
              ready: @escaping @Sendable () -> Void, exited: @escaping @Sendable (Int) -> Void) throws -> Session {
        let callbacks = Session.Callbacks(ready: ready, exited: exited)
        var error: Int32 = 0
        let pointer = Self.withStrings(command) { argv in
            Self.withStrings(environment.map { "\($0.key)=\($0.value)" }) { envp in
                openFn(argv, envp, folder, Int32(columns), Int32(rows), { context in
                    guard let context else { return }
                    Unmanaged<Session.Callbacks>.fromOpaque(context).takeUnretainedValue().ready()
                }, { context, code in
                    guard let context else { return }
                    Unmanaged<Session.Callbacks>.fromOpaque(context).takeUnretainedValue().exited(Int(code))
                }, Unmanaged.passUnretained(callbacks).toOpaque(), &error)
            }
        }
        guard let pointer else {
            throw KLinuxError(text: error == -2 ? "\(command.first ?? "The program") isn't there." : "The terminal couldn't start (error \(-error)).")
        }
        return Session(engine: self, pointer: pointer, callbacks: callbacks)
    }

    private static func withStrings<R>(_ strings: [String], _ body: (Strings?) -> R) -> R {
        let copies = strings.map { strdup($0) }
        defer { copies.forEach { free($0) } }
        var list: [UnsafePointer<CChar>?] = copies.map { $0.map { UnsafePointer($0) } }
        list.append(nil)
        return list.withUnsafeBufferPointer { body($0.baseAddress) }
    }
}
