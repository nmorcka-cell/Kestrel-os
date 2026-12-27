//
//  KDropServer.swift
//  Kestrel OS
//
//  Dropzone's small web server. A phone or computer on the same Wi-Fi opens
//  its page, types the PIN, and can take files from and put files into one
//  folder of Kestrel Files. It runs only while Dropzone has it switched on.
//
import CryptoKit
import Foundation
import Network

@available(iOS 26.0, *)
@MainActor
final class KDropServer: ObservableObject {
    static let shared = KDropServer()

    enum State: Equatable { case off, starting, on, failed(String) }

    struct Event: Identifiable {
        let id = UUID()
        let date = Date()
        let symbol: String
        let text: String
    }

    @Published private(set) var state = State.off
    @Published private(set) var address: String?
    @Published private(set) var pin = ""
    @Published private(set) var events: [Event] = []
    /// Words sent from the other device.
    @Published var received: String?
    @Published var isReadOnly = false { didSet { settings.isReadOnly = isReadOnly } }

    static let port: UInt16 = 8088
    private var listener: NWListener?
    private let settings = KDropSettings()
    private let queue = DispatchQueue(label: "kestrel.drop")

    func start(folder: URL) {
        stop()
        state = .starting
        pin = String(format: "%06d", Int.random(in: 0..<1_000_000))
        settings.reset(pin: pin, folder: folder.standardizedFileURL.resolvingSymlinksInPath(), isReadOnly: isReadOnly)
        do {
            let options = NWParameters.tcp
            options.allowLocalEndpointReuse = true
            options.prohibitedInterfaceTypes = [.cellular]
            let port = NWEndpoint.Port(rawValue: Self.port) ?? .any
            let listener = try NWListener(using: options, on: port)
            let settings = settings, queue = queue
            listener.newConnectionHandler = { connection in
                KDropConnection(connection, settings: settings, queue: queue) { symbol, text, words in
                    Task { @MainActor in KDropServer.shared.note(symbol, text, words) }
                }.start()
            }
            listener.stateUpdateHandler = { state in
                Task { @MainActor in KDropServer.shared.changed(state) }
            }
            listener.start(queue: queue)
            self.listener = listener
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func stop() {
        listener?.stateUpdateHandler = nil
        listener?.cancel()
        listener = nil
        settings.reset(pin: "", folder: nil, isReadOnly: true)
        address = nil
        state = .off
    }

    private func changed(_ new: NWListener.State) {
        switch new {
        case .ready:
            address = Self.wifiAddress().map { "http://\($0):\(Self.port)" }
            state = address == nil ? .failed("Connect to Wi-Fi first, then turn Dropzone on again.") : .on
        case .failed(let error), .waiting(let error):
            stop()
            state = .failed(error.localizedDescription)
        case .setup, .cancelled: break
        @unknown default: break
        }
    }

    private func note(_ symbol: String, _ text: String, _ words: String?) {
        events.insert(Event(symbol: symbol, text: text), at: 0)
        events = Array(events.prefix(50))
        if let words { received = words }
    }

    /// This iPad's address on the Wi-Fi (or cable) it is on.
    static func wifiAddress() -> String? {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return nil }
        defer { freeifaddrs(first) }
        var found: [String: String] = [:]
        var next = first
        while let item = next {
            next = item.pointee.ifa_next
            guard let address = item.pointee.ifa_addr, address.pointee.sa_family == UInt8(AF_INET) else { continue }
            let name = String(cString: item.pointee.ifa_name)
            guard name.hasPrefix("en") || name.hasPrefix("bridge") else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                found[name] = String(cString: host)
            }
        }
        return found["en0"] ?? found.sorted { $0.key < $1.key }.first?.value
    }
}

/// What connections need to know, safe to read from any thread.
final class KDropSettings: @unchecked Sendable {
    private let lock = NSLock()
    private var pin = ""
    private var keys: Set<String> = []
    private var wrong = 0
    private var _folder: URL?
    private var _isReadOnly = false

    var folder: URL? { lock.withLock { _folder } }
    var isReadOnly: Bool {
        get { lock.withLock { _isReadOnly } }
        set { lock.withLock { _isReadOnly = newValue } }
    }

    func reset(pin: String, folder: URL?, isReadOnly: Bool) {
        lock.withLock {
            self.pin = pin
            _folder = folder
            _isReadOnly = isReadOnly
            keys = []
            wrong = 0
        }
    }

    /// A key for the right PIN. After 10 wrong ones, no PIN works until restart.
    func key(for tried: String) -> String? {
        lock.withLock {
            guard !pin.isEmpty, wrong < 10 else { return nil }
            guard tried == pin else { wrong += 1; return nil }
            let key = SymmetricKey(size: .bits256).withUnsafeBytes { $0.map { String(format: "%02x", $0) }.joined() }
            keys.insert(key)
            return key
        }
    }

    func isRight(_ key: String?) -> Bool { lock.withLock { key.map(keys.contains) ?? false } }

    /// A file inside the shared folder, or nil for anything outside it.
    func file(_ path: String) -> URL? {
        guard let folder else { return nil }
        let parts = path.split(separator: "/").map(String.init)
        guard !parts.contains(where: { $0 == ".." || $0 == "." || $0.contains("\0") }) else { return nil }
        let url = parts.reduce(folder) { $0.appendingPathComponent($1) }.resolvingSymlinksInPath()
        return url.path == folder.path || url.path.hasPrefix(folder.path + "/") ? url : nil
    }
}

/// One browser connection: reads one request, answers it and closes.
final class KDropConnection: @unchecked Sendable {
    private let connection: NWConnection
    private let settings: KDropSettings
    private let queue: DispatchQueue
    private let note: @Sendable (String, String, String?) -> Void
    private var head = Data()

    init(_ connection: NWConnection, settings: KDropSettings, queue: DispatchQueue, note: @escaping @Sendable (String, String, String?) -> Void) {
        self.connection = connection
        self.settings = settings
        self.queue = queue
        self.note = note
    }

    func start() {
        connection.stateUpdateHandler = { [self] state in
            switch state {
            case .failed, .cancelled: connection.stateUpdateHandler = nil
            default: break
            }
        }
        connection.start(queue: queue)
        readHead()
    }

    // MARK: Reading

    private struct Request {
        var method = "", path = "", query: [String: String] = [:], headers: [String: String] = [:]
        var length: Int { Int(headers["content-length"] ?? "") ?? 0 }
    }

    private func readHead() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 32_768) { [self] data, _, isDone, error in
            guard error == nil, let data, !data.isEmpty else { connection.cancel(); return }
            head.append(data)
            if let end = head.range(of: Data("\r\n\r\n".utf8)) {
                let rest = Data(head[end.upperBound...])
                guard let request = Self.parse(head[..<end.lowerBound]) else { return answer(400, "Bad request") }
                handle(request, rest)
            } else if head.count > 65_536 || isDone {
                connection.cancel()
            } else {
                readHead()
            }
        }
    }

    private static func parse(_ data: Data) -> Request? {
        let lines = String(decoding: data, as: UTF8.self).components(separatedBy: "\r\n")
        let first = (lines.first ?? "").split(separator: " ")
        guard first.count >= 2, let parts = URLComponents(string: String(first[1])) else { return nil }
        var request = Request(method: String(first[0]), path: parts.path)
        for item in parts.queryItems ?? [] { request.query[item.name] = item.value ?? "" }
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            request.headers[line[..<colon].lowercased()] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        return request
    }

    /// Reads a short body whole.
    private func body(_ request: Request, _ start: Data, limit: Int = 1_000_000, then: @escaping (Data) -> Void) {
        guard request.length <= limit else { return answer(413, "Too much") }
        if start.count >= request.length { return then(start.prefix(request.length)) }
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [self] data, _, _, error in
            guard error == nil, let data, !data.isEmpty else { connection.cancel(); return }
            body(request, start + data, limit: limit, then: then)
        }
    }

    // MARK: Answering

    private func handle(_ request: Request, _ rest: Data) {
        switch (request.method, request.path) {
        case ("GET", "/"):
            return answer(200, KDropPage.html, type: "text/html; charset=utf-8")
        case ("POST", "/pin"):
            return body(request, rest, limit: 64) { [self] data in
                guard let key = settings.key(for: String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)) else {
                    note("xmark.shield", "A wrong PIN was tried", nil)
                    return answer(403, "Wrong PIN")
                }
                note("person.crop.circle.badge.checkmark", "Connected: \(Self.device(request.headers["user-agent"]))", nil)
                answer(200, key)
            }
        default: break
        }
        // A page of another site can't know the key, so it can't use any of this.
        guard settings.isRight(request.headers["x-key"] ?? (request.path == "/file" ? request.query["key"] : nil)) else { return answer(403, "Type the PIN first") }
        guard let url = settings.file(request.query["path"] ?? "") else { return answer(404, "Not found") }
        switch (request.method, request.path) {
        case ("GET", "/list"): list(url)
        case ("GET", "/file"): send(url)
        case ("PUT", "/file"): receive(request, rest, in: url)
        case ("POST", "/text"):
            body(request, rest) { [self] data in
                let words = String(decoding: data, as: UTF8.self)
                note("text.bubble", "Words arrived", words)
                answer(200, "ok")
            }
        default: answer(404, "Not found")
        }
    }

    private static func device(_ agent: String?) -> String {
        let agent = agent ?? ""
        for (sign, name) in [("iPhone", "iPhone"), ("iPad", "iPad"), ("Android", "Android device"), ("Windows", "Windows PC"), ("Macintosh", "Mac"), ("CrOS", "Chromebook"), ("Linux", "Linux computer")] where agent.contains(sign) { return name }
        return "a device"
    }

    private func list(_ folder: URL) {
        struct Row: Encodable { let name: String, isFolder: Bool, size: Int, date: Double }
        struct Page: Encodable { let rows: [Row], readOnly: Bool }
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles])) ?? []
        let rows = urls.map { url -> Row in
            let values = try? url.resourceValues(forKeys: keys)
            return Row(name: url.lastPathComponent, isFolder: values?.isDirectory ?? false, size: values?.fileSize ?? 0,
                       date: (values?.contentModificationDate?.timeIntervalSince1970 ?? 0) * 1000)
        }
        .sorted { $0.isFolder != $1.isFolder ? $0.isFolder : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let data = (try? JSONEncoder().encode(Page(rows: rows, readOnly: settings.isReadOnly))) ?? Data("{}".utf8)
        answer(200, data, type: "application/json")
    }

    private func send(_ url: URL) {
        guard let handle = try? FileHandle(forReadingFrom: url), let size = (try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]))?.fileSize else { return answer(404, "Not found") }
        let name = url.lastPathComponent.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "file"
        note("arrow.up.circle", "Sent \(url.lastPathComponent)", nil)
        // Always a download, so a web page in Kestrel Files can't run here with the key.
        connection.send(content: Self.top(200, length: size, type: "application/octet-stream", more: "Content-Disposition: attachment; filename*=UTF-8''\(name)\r\n"), completion: .contentProcessed { [self] error in
            if error == nil { pour(handle) } else { connection.cancel() }
        })
    }

    private func pour(_ handle: FileHandle) {
        guard let part = try? handle.read(upToCount: 262_144), !part.isEmpty else {
            try? handle.close()
            return connection.send(content: nil, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { [self] _ in connection.cancel() })
        }
        connection.send(content: part, completion: .contentProcessed { [self] error in
            if error == nil { pour(handle) } else { try? handle.close(); connection.cancel() }
        })
    }

    private func receive(_ request: Request, _ rest: Data, in folder: URL) {
        guard !settings.isReadOnly else { return answer(403, "Dropzone only sends files right now") }
        let name = (request.query["name"] ?? "").replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !name.hasPrefix("."), name.utf8.count < 240, !name.contains("\0") else { return answer(400, "Bad name") }
        let room = (try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage ?? .max
        guard Int64(request.length) < room - 200_000_000 else { return answer(507, "Not enough space on the iPad") }
        // Under a hidden name until it is whole.
        let part = folder.appendingPathComponent(".drop-\(UUID().uuidString)")
        guard FileManager.default.createFile(atPath: part.path, contents: nil), let handle = try? FileHandle(forWritingTo: part) else { return answer(500, "Couldn't save") }
        write(rest.prefix(request.length), left: request.length, handle: handle, part: part) { [self] isWhole in
            guard isWhole else { try? FileManager.default.removeItem(at: part); connection.cancel(); return }
            var target = folder.appendingPathComponent(name)
            let base = target.deletingPathExtension().lastPathComponent, ending = target.pathExtension
            var number = 2
            while FileManager.default.fileExists(atPath: target.path) {
                target = folder.appendingPathComponent(ending.isEmpty ? "\(base) \(number)" : "\(base) \(number).\(ending)")
                number += 1
            }
            do {
                try FileManager.default.moveItem(at: part, to: target)
                note("arrow.down.circle.fill", "Got \(target.lastPathComponent)", nil)
                answer(200, "ok")
            } catch {
                try? FileManager.default.removeItem(at: part)
                answer(500, "Couldn't save")
            }
        }
    }

    private func write(_ data: Data, left: Int, handle: FileHandle, part: URL, done: @escaping (Bool) -> Void) {
        do { try handle.write(contentsOf: data) } catch { try? handle.close(); return done(false) }
        let left = left - data.count
        guard left > 0 else { try? handle.close(); return done(true) }
        connection.receive(minimumIncompleteLength: 1, maximumLength: min(left, 262_144)) { [self] data, _, _, error in
            guard error == nil, let data, !data.isEmpty else { try? handle.close(); return done(false) }
            write(data, left: left, handle: handle, part: part, done: done)
        }
    }

    private static func top(_ code: Int, length: Int, type: String, more: String = "") -> Data {
        let words = [200: "OK", 400: "Bad Request", 403: "Forbidden", 404: "Not Found", 413: "Too Large", 507: "No Space"][code] ?? "Error"
        return Data(("HTTP/1.1 \(code) \(words)\r\nContent-Type: \(type)\r\nContent-Length: \(length)\r\nConnection: close\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nX-Frame-Options: DENY\r\nReferrer-Policy: no-referrer\r\nContent-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; img-src data:\r\n" + more + "\r\n").utf8)
    }

    private func answer(_ code: Int, _ text: String, type: String = "text/plain; charset=utf-8") { answer(code, Data(text.utf8), type: type) }

    private func answer(_ code: Int, _ data: Data, type: String) {
        connection.send(content: Self.top(code, length: data.count, type: type) + data, contentContext: .finalMessage, isComplete: true,
                        completion: .contentProcessed { [self] _ in connection.cancel() })
    }
}

enum KDropPage {
    static let html = """
    <!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Kestrel Dropzone</title><style>
    :root{color-scheme:light dark;--card:light-dark(#fff,#1b2140);--line:light-dark(#dde3f2,#2c3560);--soft:light-dark(#5a6484,#a3add0)}
    *{box-sizing:border-box}body{margin:0;font:16px/1.45 system-ui,sans-serif;background:light-dark(linear-gradient(160deg,#dff3ff,#eef0ff),#0f1328);background:linear-gradient(160deg,light-dark(#d8f1ff,#101a3c),light-dark(#eceaff,#170f33)) fixed;min-height:100vh}
    main{max-width:720px;margin:auto;padding:28px 18px 60px}h1{font-size:26px;margin:0 0 4px}p{margin:0 0 18px;color:var(--soft)}
    .card{background:var(--card);border-radius:22px;padding:18px;margin-bottom:16px;box-shadow:0 8px 30px #1030800f}
    button,label.b{font:600 16px system-ui;border:0;border-radius:999px;padding:12px 20px;background:#1f6cf0;color:#fff;cursor:pointer;display:inline-block}
    button.q{background:none;color:#1f6cf0;padding:8px 4px}input[type=text],textarea{font:inherit;width:100%;padding:13px 16px;border-radius:14px;border:1px solid var(--line);background:transparent;color:inherit}
    #pin{font-size:30px;letter-spacing:.35em;text-align:center;margin-bottom:12px}#drop{border:2px dashed #1f6cf088;border-radius:18px;padding:26px;text-align:center}#drop.over{background:#1f6cf022}
    .row{display:flex;gap:12px;align-items:center;padding:12px 4px;border-top:1px solid var(--line);width:100%;text-align:left;background:none;color:inherit;border-radius:0;font-weight:400}
    .row b{flex:1;font-weight:500;overflow-wrap:anywhere}.row small{color:var(--soft);white-space:nowrap}progress{width:100%;margin-top:12px}[hidden]{display:none!important}.err{color:#e0355f}
    </style></head><body><main><h1>Kestrel Dropzone</h1><p>Files go straight to and from the iPad over this Wi-Fi.</p>
    <form class="card" id="gate"><label for="pin">Type the PIN on the iPad</label><input id="pin" type="text" inputmode="numeric" autocomplete="off" maxlength="6" autofocus><button>Connect</button> <span class="err" id="no" role="alert"></span></form>
    <div id="app" hidden><section class="card" id="up"><div id="drop"><label class="b">Choose files<input id="pick" type="file" multiple hidden></label><p style="margin:12px 0 0">or drop them here</p></div><progress id="bar" max="1" value="0" hidden></progress><div id="say" role="status"></div></section>
    <section class="card"><label for="words">Send words to the iPad</label><textarea id="words" rows="2" style="margin:8px 0"></textarea><button id="send">Send</button></section>
    <section class="card"><div id="crumb"></div><div id="list"></div></section></div></main><script>
    let key='',path='';const $=i=>document.getElementById(i),q=encodeURIComponent
    $('gate').onsubmit=async e=>{e.preventDefault();const r=await fetch('/pin',{method:'POST',body:$('pin').value});if(!r.ok){$('no').textContent='Wrong PIN';$('pin').select();return}key=await r.text();$('gate').hidden=true;$('app').hidden=false;list()}
    const size=n=>n<1e3?n+' B':n<1e6?(n/1e3).toFixed(0)+' KB':n<1e9?(n/1e6).toFixed(1)+' MB':(n/1e9).toFixed(2)+' GB'
    async function list(){const r=await fetch('/list?path='+q(path),{headers:{'X-Key':key}});if(!r.ok)return;const d=await r.json();$('up').hidden=d.readOnly;const l=$('list');l.replaceChildren();const c=$('crumb');c.replaceChildren();if(path){const b=document.createElement('button');b.className='q';b.textContent='‹ Back';b.onclick=()=>{path=path.split('/').slice(0,-1).join('/');list()};c.append(b)}else c.textContent='On the iPad'
    for(const f of d.rows){const b=document.createElement('button');b.className='row';const n=document.createElement('b'),s=document.createElement('small'),i=document.createElement('span');i.textContent=f.isFolder?'📁':'📄';n.textContent=f.name;s.textContent=f.isFolder?'':size(f.size);b.append(i,n,s);const p=path?path+'/'+f.name:f.name;b.onclick=()=>{if(f.isFolder){path=p;list()}else location.href='/file?path='+q(p)+'&key='+key};l.append(b)}
    if(!d.rows.length){const p=document.createElement('p');p.textContent='Nothing here yet.';l.append(p)}}
    function put(f){return new Promise((ok,no)=>{const x=new XMLHttpRequest();x.open('PUT','/file?path='+q(path)+'&name='+q(f.name));x.setRequestHeader('X-Key',key);x.upload.onprogress=e=>{$('bar').value=e.loaded/(e.total||1)};x.onload=()=>x.status==200?ok():no(x.responseText);x.onerror=()=>no('The connection broke');x.send(f)})}
    async function all(files){$('bar').hidden=false;let n=0;for(const f of files){$('say').textContent='Sending '+f.name;try{await put(f);n++}catch(e){$('say').textContent=f.name+': '+e;$('bar').hidden=true;return list()}}$('bar').hidden=true;$('say').textContent=n+(n==1?' file':' files')+' sent';list()}
    $('pick').onchange=e=>all([...e.target.files]);const d=$('drop');d.ondragover=e=>{e.preventDefault();d.className='over'};d.ondragleave=()=>d.className='';d.ondrop=e=>{e.preventDefault();d.className='';all([...e.dataTransfer.files])}
    $('send').onclick=async()=>{const w=$('words');if(!w.value)return;const r=await fetch('/text',{method:'POST',headers:{'X-Key':key},body:w.value});if(r.ok)w.value=''}
    </script></body></html>
    """
}
