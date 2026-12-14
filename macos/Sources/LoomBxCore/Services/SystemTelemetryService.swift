import Darwin
import Foundation
import IOKit.ps

/// Zero-dependency native macOS hardware telemetry via Mach, IOKit, sysctl, and getifaddrs.
public final class SystemTelemetryCollector {
    private var prevCPU: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?
    private var prevNet: (rx: UInt64, tx: UInt64, time: Date)?
    private let chipName: String

    public init() {
        self.chipName = Self.readChipName()
    }

    public func sample() -> SystemSnapshot {
        let cpu = readCPUPercent()
        let (memUsed, memTotal) = readMemoryGB()
        let (diskFree, diskTotal) = readDiskGB()
        let (rxKB, txKB) = readNetworkKBps()
        let battery = readBatteryInfo()
        let thermal = readThermalLabel()
        let uptime = readUptimeFormatted()

        return SystemSnapshot(
            cpuPercent: cpu,
            memoryUsedGB: memUsed,
            memoryTotalGB: memTotal,
            diskFreeGB: diskFree,
            diskTotalGB: diskTotal,
            networkDownKBps: rxKB,
            networkUpKBps: txKB,
            batteryPercent: battery.percent,
            isCharging: battery.isCharging,
            isPluggedIn: battery.isPluggedIn,
            thermalLabel: thermal,
            uptimeFormatted: uptime,
            chipName: chipName
        )
    }

    private func readCPUPercent() -> Double {
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        var info = host_cpu_load_info_data_t()
        let kerr = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard kerr == KERN_SUCCESS else { return 0 }
        let user = UInt64(info.cpu_ticks.0)
        let sys = UInt64(info.cpu_ticks.1)
        let idle = UInt64(info.cpu_ticks.2)
        let nice = UInt64(info.cpu_ticks.3)
        defer { prevCPU = (user, sys, idle, nice) }

        guard let prev = prevCPU else { return 0 }
        let dUser = user >= prev.user ? user - prev.user : 0
        let dSys = sys >= prev.system ? sys - prev.system : 0
        let dIdle = idle >= prev.idle ? idle - prev.idle : 0
        let dNice = nice >= prev.nice ? nice - prev.nice : 0
        let total = dUser + dSys + dIdle + dNice
        guard total > 0 else { return 0 }
        return min(100, max(0, (Double(dUser + dSys + dNice) / Double(total)) * 100.0))
    }

    private func readMemoryGB() -> (used: Double, total: Double) {
        let totalBytes = Double(ProcessInfo.processInfo.physicalMemory)
        let totalGB = totalBytes / 1_073_741_824.0

        var vmStat = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let kerr = withUnsafeMutablePointer(to: &vmStat) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard kerr == KERN_SUCCESS else { return (0, totalGB) }
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let usedPages = UInt64(vmStat.active_count) + UInt64(vmStat.wire_count) + UInt64(vmStat.compressor_page_count)
        let usedGB = (Double(usedPages) * Double(pageSize)) / 1_073_741_824.0
        return (min(totalGB, usedGB), totalGB)
    }

    private func readDiskGB() -> (free: Double, total: Double) {
        let home = URL(fileURLWithPath: "/")
        guard let values = try? home.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]),
              let total = values.volumeTotalCapacity else {
            return (0, 0)
        }
        let free = values.volumeAvailableCapacityForImportantUsage ?? 0
        return (Double(free) / 1_000_000_000.0, Double(total) / 1_000_000_000.0)
    }

    private func readNetworkKBps() -> (down: Double, up: Double) {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return (0, 0) }
        defer { freeifaddrs(ifaddr) }

        var rx: UInt64 = 0
        var tx: UInt64 = 0
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let current = cursor {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            if isUp && !isLoopback, let addr = current.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK),
               let data = current.pointee.ifa_data {
                let netData = data.assumingMemoryBound(to: if_data.self).pointee
                rx += UInt64(netData.ifi_ibytes)
                tx += UInt64(netData.ifi_obytes)
            }
            cursor = current.pointee.ifa_next
        }

        let now = Date()
        defer { prevNet = (rx, tx, now) }
        guard let prev = prevNet else { return (0, 0) }
        let dt = max(0.2, now.timeIntervalSince(prev.time))
        let dRx = rx >= prev.rx ? Double(rx - prev.rx) : 0
        let dTx = tx >= prev.tx ? Double(tx - prev.tx) : 0
        return ((dRx / 1024.0) / dt, (dTx / 1024.0) / dt)
    }

    private func readBatteryInfo() -> (percent: Int?, isCharging: Bool, isPluggedIn: Bool) {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return (nil, false, true)
        }
        for ps in list {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, ps)?.takeUnretainedValue() as? [String: Any] else { continue }
            if let cur = desc[kIOPSCurrentCapacityKey] as? Int,
               let maxCap = desc[kIOPSMaxCapacityKey] as? Int, maxCap > 0 {
                let pct = min(100, max(0, (cur * 100) / maxCap))
                let charging = (desc[kIOPSIsChargingKey] as? Bool) ?? false
                let state = (desc[kIOPSPowerSourceStateKey] as? String) ?? ""
                return (pct, charging, state == kIOPSACPowerValue)
            }
        }
        return (nil, false, true)
    }

    private func readThermalLabel() -> String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: "Nominal"
        case .fair: "Warm"
        case .serious: "Elevated"
        case .critical: "Throttled"
        @unknown default: "Nominal"
        }
    }

    private func readUptimeFormatted() -> String {
        let secs = Int(ProcessInfo.processInfo.systemUptime)
        let days = secs / 86400
        let hrs = (secs % 86400) / 3600
        let mins = (secs % 3600) / 60
        if days > 0 { return "\(days)d \(hrs)h" }
        return "\(hrs)h \(mins)m"
    }

    private static func readChipName() -> String {
        var size: Int = 0
        sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0)
        if size > 0 {
            var buf = [CChar](repeating: 0, count: size)
            sysctlbyname("machdep.cpu.brand_string", &buf, &size, nil, 0)
            let bytes = buf.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
            let str = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            if !str.isEmpty { return str }
        }
        return "Apple Silicon"
    }
}
