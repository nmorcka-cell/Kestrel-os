//
//  KPulse.swift
//  Kestrel OS
//
//  Pulse: what the iPad and Kestrel OS are doing. Every number is read from
//  iPadOS. Other apps' activity can't be seen from inside an app.
//
import Charts
import Darwin
import SwiftUI

struct KPulseSample: Identifiable {
    let id: Int
    var cpu = 0.0            // the whole iPad, 0...100
    var kestrel = 0.0        // Kestrel OS, 100 is one core
    var memory = 0.0         // Kestrel OS, in MB
    var down = 0.0           // KB a second
    var up = 0.0
}

/// Reads the numbers.
enum KPulseReader {
    static func cpuTicks() -> (used: UInt64, all: UInt64)? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return nil }
        let t = info.cpu_ticks
        let used = UInt64(t.0) + UInt64(t.1) + UInt64(t.3)
        return (used, used + UInt64(t.2))
    }

    /// Processor use of Kestrel OS, and how many threads it has.
    static func ownCPU() -> (percent: Double, threads: Int) {
        var list: thread_act_array_t?
        var count = mach_msg_type_number_t()
        guard task_threads(mach_task_self_, &list, &count) == KERN_SUCCESS, let list else { return (0, 0) }
        defer { vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: list)), vm_size_t(Int(count) * MemoryLayout<thread_t>.stride)) }
        var total = 0.0
        for i in 0..<Int(count) {
            var info = thread_basic_info()
            var size = mach_msg_type_number_t(MemoryLayout<thread_basic_info>.size / MemoryLayout<integer_t>.size)
            let result = withUnsafeMutablePointer(to: &info) { pointer in
                pointer.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { thread_info(list[i], thread_flavor_t(THREAD_BASIC_INFO), $0, &size) }
            }
            if result == KERN_SUCCESS, info.flags & TH_FLAGS_IDLE == 0 { total += Double(info.cpu_usage) / Double(TH_USAGE_SCALE) * 100 }
            mach_port_deallocate(mach_task_self_, list[i])
        }
        return (total, Int(count))
    }

    static func ownMemory() -> UInt64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return result == KERN_SUCCESS ? info.phys_footprint : 0
    }

    /// Bytes in and out over Wi-Fi and cellular since the iPad started.
    static func network() -> (down: UInt64, up: UInt64) {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return (0, 0) }
        defer { freeifaddrs(first) }
        var down: UInt64 = 0, up: UInt64 = 0, next = first
        while let item = next {
            next = item.pointee.ifa_next
            guard let address = item.pointee.ifa_addr, address.pointee.sa_family == UInt8(AF_LINK), let data = item.pointee.ifa_data else { continue }
            let name = String(cString: item.pointee.ifa_name)
            guard name.hasPrefix("en") || name.hasPrefix("pdp_ip") else { continue }
            let numbers = data.assumingMemoryBound(to: if_data.self).pointee
            down += UInt64(numbers.ifi_ibytes)
            up += UInt64(numbers.ifi_obytes)
        }
        return (down, up)
    }

    static func disk() -> (free: Int64, total: Int64) {
        let values = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey])
        return (values?.volumeAvailableCapacityForImportantUsage ?? 0, Int64(values?.volumeTotalCapacity ?? 0))
    }
}

@available(iOS 26.0, *)
@MainActor
final class KPulseModel: ObservableObject {
    @Published private(set) var samples: [KPulseSample] = []
    @Published private(set) var threads = 0
    @Published private(set) var disk = KPulseReader.disk()
    @Published private(set) var canUse: UInt64 = 0
    private var ticks: (used: UInt64, all: UInt64)?
    private var bytes: (down: UInt64, up: UInt64)?
    private var at = Date()
    private var count = 0

    var last: KPulseSample { samples.last ?? KPulseSample(id: 0) }

    func read() {
        count += 1
        var sample = KPulseSample(id: count)
        let now = Date(), passed = max(0.2, now.timeIntervalSince(at))
        at = now
        if let new = KPulseReader.cpuTicks() {
            if let ticks, new.all > ticks.all, new.used >= ticks.used { sample.cpu = Double(new.used - ticks.used) / Double(new.all - ticks.all) * 100 }
            ticks = new
        }
        let own = KPulseReader.ownCPU()
        sample.kestrel = own.percent
        threads = own.threads
        sample.memory = Double(KPulseReader.ownMemory()) / 1_048_576
        canUse = UInt64(os_proc_available_memory())
        let new = KPulseReader.network()
        // The counters go back to 0 after 4 GB.
        if let bytes, new.down >= bytes.down, new.up >= bytes.up {
            sample.down = Double(new.down - bytes.down) / 1024 / passed
            sample.up = Double(new.up - bytes.up) / 1024 / passed
        }
        bytes = new
        samples.append(sample)
        if samples.count > 60 { samples.removeFirst() }
        if count % 15 == 0 { disk = KPulseReader.disk() }
    }
}

@available(iOS 26.0, *)
struct KPulseApp: View {
    @StateObject private var model = KPulseModel()
    @ObservedObject private var battery = KBattery.shared
    @ObservedObject private var linux = KLinux.shared
    @State private var processes: [Process] = []
    @State private var heat = ProcessInfo.processInfo.thermalState

    struct Process: Identifiable, Equatable { let id: Int; let time: String; let name: String }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 16)], spacing: 16) {
                    graph("Processor", "\(Int(model.last.cpu))%", "Kestrel OS: \(Int(model.last.kestrel))% of one core, \(model.threads) threads", .pink, top: 100) { $0.cpu }
                    graph("Kestrel's Memory", Self.size(model.last.memory), model.canUse > 0 ? "\(Self.size(Double(model.canUse) / 1_048_576)) more before iPadOS stops it" : "Used right now", .purple, top: nil) { $0.memory }
                    graph("Download", Self.speed(model.last.down), "Upload: \(Self.speed(model.last.up))", .cyan, top: nil) { $0.down }
                    storage
                    facts
                    linuxCard
                }
                .padding(18)
            }
            .navigationTitle("Pulse")
            .kPage()
        }
        .task {
            while !Task.isCancelled {
                model.read()
                heat = ProcessInfo.processInfo.thermalState
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
        .task(id: linux.isRunning) {
            while !Task.isCancelled, linux.isRunning {
                await list()
                try? await Task.sleep(nanoseconds: 4_000_000_000)
            }
        }
    }

    private func graph(_ title: String, _ value: String, _ detail: String, _ color: Color, top: Double?, of number: @escaping (KPulseSample) -> Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(value).font(.system(.title, design: .rounded, weight: .bold)).monospacedDigit().contentTransition(.numericText())
            Chart(model.samples) { sample in
                AreaMark(x: .value("Time", sample.id), y: .value(title, number(sample)))
                    .foregroundStyle(LinearGradient(colors: [color.opacity(0.45), color.opacity(0.03)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Time", sample.id), y: .value(title, number(sample))).foregroundStyle(color).lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartXScale(domain: max(0, model.last.id - 59)...max(59, model.last.id))
            .chartYScale(domain: 0...(top ?? max(1, (model.samples.map(number).max() ?? 1) * 1.2)))
            .frame(height: 74)
            .accessibilityHidden(true)
            Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kCard()
    }

    private var storage: some View {
        let total = Double(max(model.disk.total, 1)), used = Double(model.disk.total - model.disk.free)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Storage").font(.headline)
            Text(ByteCountFormatter.string(fromByteCount: model.disk.free, countStyle: .file) + " free").font(.system(.title, design: .rounded, weight: .bold))
            ProgressView(value: min(1, max(0, used / total))).tint(.orange)
            Text("of " + ByteCountFormatter.string(fromByteCount: model.disk.total, countStyle: .file)).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kCard()
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("iPad").font(.headline)
            LabeledContent("Battery", value: "\(battery.percent)%")
            LabeledContent("Heat") { Text(heatName).foregroundStyle(heat == .nominal ? .green : heat == .fair ? .yellow : .red) }
            LabeledContent("Low Power Mode", value: battery.lowPower ? "On" : "Off")
            LabeledContent("Cores", value: "\(ProcessInfo.processInfo.activeProcessorCount)")
            LabeledContent("Memory", value: ByteCountFormatter.string(fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory), countStyle: .memory))
            LabeledContent("On For") { Text(Duration.seconds(ProcessInfo.processInfo.systemUptime), format: .units(allowed: [.days, .hours, .minutes], width: .narrow)) }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kCard()
    }

    private var heatName: String {
        switch heat {
        case .nominal: return "Cool"
        case .fair: return "Warm"
        case .serious: return "Hot"
        case .critical: return "Too Hot"
        @unknown default: return "Unknown"
        }
    }

    private var linuxCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Linux Programs").font(.headline)
            if !linux.isRunning {
                Text("Linux isn't running. Open Terminal to start it.").font(.subheadline).foregroundStyle(.secondary)
            } else if processes.isEmpty {
                Text("Nothing but Linux itself.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(processes) { process in
                HStack {
                    Text("\(process.id)").foregroundStyle(.secondary).frame(width: 38, alignment: .leading)
                    Text(process.name).lineLimit(1)
                    Spacer()
                    Text(process.time).foregroundStyle(.secondary)
                    Button("End \(process.name)", systemImage: "xmark.circle.fill") {
                        Task { _ = try? await linux.run("kill \(process.id); sleep 1; kill -9 \(process.id) 2>/dev/null"); await list() }
                    }
                    .labelStyle(.iconOnly).foregroundStyle(.secondary).buttonStyle(.plain)
                }
                .font(.caption.monospaced())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kCard()
    }

    private func list() async {
        guard let output = try? await linux.run("ps -o pid,time,args").output else { return }
        processes = output.split(separator: "\n").dropFirst().compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard parts.count == 3, let id = Int(parts[0]), id > 1, !parts[2].contains("ps -o pid,time,args") else { return nil }
            return Process(id: id, time: String(parts[1]), name: String(parts[2]))
        }
    }

    private static func size(_ megabytes: Double) -> String { megabytes >= 1024 ? String(format: "%.1f GB", megabytes / 1024) : "\(Int(megabytes)) MB" }
    private static func speed(_ kilobytes: Double) -> String { kilobytes >= 1024 ? String(format: "%.1f MB/s", kilobytes / 1024) : "\(Int(kilobytes)) KB/s" }
}
