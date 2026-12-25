import Darwin
import Foundation
import IOKit.ps

public final class TelemetrySampler {
    private struct CoreTicks {
        let user: UInt64
        let system: UInt64
        let idle: UInt64
        let nice: UInt64
    }

    private var previousCoreTicks: [CoreTicks] = []
    private var previousNetIn: UInt64 = 0
    private var previousNetOut: UInt64 = 0
    private var previousNetDate: Date?

    public init() {}

    public func sampleCPU() -> CPUMetrics {
        var numCPUs: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &numCPUs,
            &cpuInfo,
            &numCPUInfo
        )

        guard result == KERN_SUCCESS, let info = cpuInfo else {
            return .zero
        }
        defer {
            let byteCount = vm_size_t(numCPUInfo) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(task_self_trap(), vm_address_t(bitPattern: info), byteCount)
        }

        let coreCount = Int(numCPUs)
        var currentTicks: [CoreTicks] = []
        currentTicks.reserveCapacity(coreCount)

        for i in 0..<coreCount {
            let base = i * Int(CPU_STATE_MAX)
            let user = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]))
            let system = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]))
            let idle = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]))
            let nice = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)]))
            currentTicks.append(CoreTicks(user: user, system: system, idle: idle, nice: nice))
        }

        defer { previousCoreTicks = currentTicks }

        guard previousCoreTicks.count == currentTicks.count else {
            return CPUMetrics(
                totalPercent: 0,
                userPercent: 0,
                systemPercent: 0,
                coreCount: coreCount,
                perCorePercents: Array(repeating: 0, count: coreCount)
            )
        }

        var sumUser: UInt64 = 0
        var sumSystem: UInt64 = 0
        var sumIdle: UInt64 = 0
        var perCore: [Double] = []
        perCore.reserveCapacity(coreCount)

        for i in 0..<coreCount {
            let prev = previousCoreTicks[i]
            let curr = currentTicks[i]
            let dUser = (curr.user &- prev.user) &+ (curr.nice &- prev.nice)
            let dSystem = curr.system &- prev.system
            let dIdle = curr.idle &- prev.idle
            let dTotal = dUser &+ dSystem &+ dIdle

            sumUser &+= dUser
            sumSystem &+= dSystem
            sumIdle &+= dIdle

            let corePct = dTotal > 0 ? (Double(dUser + dSystem) / Double(dTotal)) * 100.0 : 0
            perCore.append(min(100, max(0, corePct)))
        }

        let grandTotal = sumUser + sumSystem + sumIdle
        let userPct = grandTotal > 0 ? (Double(sumUser) / Double(grandTotal)) * 100.0 : 0
        let sysPct = grandTotal > 0 ? (Double(sumSystem) / Double(grandTotal)) * 100.0 : 0

        return CPUMetrics(
            totalPercent: min(100, max(0, userPct + sysPct)),
            userPercent: min(100, max(0, userPct)),
            systemPercent: min(100, max(0, sysPct)),
            coreCount: coreCount,
            perCorePercents: perCore
        )
    }

    public func sampleMemory() -> MemoryMetrics {
        let total = ProcessInfo.processInfo.physicalMemory
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)

        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)

        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }

        guard kr == KERN_SUCCESS else { return .zero }

        let ps = UInt64(pageSize)
        let active = UInt64(vmStats.active_count) * ps
        let wired = UInt64(vmStats.wire_count) * ps
        let compressed = UInt64(vmStats.compressor_page_count) * ps
        let used = min(total, active + wired + compressed)

        return MemoryMetrics(
            totalBytes: total,
            usedBytes: used,
            activeBytes: active,
            wiredBytes: wired,
            compressedBytes: compressed
        )
    }

    public func sampleNetwork(now: Date = Date()) -> NetworkMetrics {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else {
            return .zero
        }
        defer { freeifaddrs(ifaddr) }

        var totalIn: UInt64 = 0
        var totalOut: UInt64 = 0

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = cursor {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0

            if isUp && !isLoopback,
               let addr = current.pointee.ifa_addr,
               addr.pointee.sa_family == UInt8(AF_LINK),
               let data = current.pointee.ifa_data {
                let netData = data.assumingMemoryBound(to: if_data.self).pointee
                totalIn &+= UInt64(netData.ifi_ibytes)
                totalOut &+= UInt64(netData.ifi_obytes)
            }
            cursor = current.pointee.ifa_next
        }

        defer {
            previousNetIn = totalIn
            previousNetOut = totalOut
            previousNetDate = now
        }

        guard let prevDate = previousNetDate else {
            return NetworkMetrics(
                downloadBytesPerSec: 0,
                uploadBytesPerSec: 0,
                totalReceivedBytes: totalIn,
                totalSentBytes: totalOut
            )
        }

        let dt = now.timeIntervalSince(prevDate)
        guard dt > 0.05 else { return .zero }

        let dIn = totalIn >= previousNetIn ? Double(totalIn - previousNetIn) : 0
        let dOut = totalOut >= previousNetOut ? Double(totalOut - previousNetOut) : 0

        return NetworkMetrics(
            downloadBytesPerSec: dIn / dt,
            uploadBytesPerSec: dOut / dt,
            totalReceivedBytes: totalIn,
            totalSentBytes: totalOut
        )
    }

    public func sampleDisk() -> DiskMetrics {
        let rootURL = URL(fileURLWithPath: "/")
        guard let values = try? rootURL.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]) else {
            return .zero
        }

        let total = UInt64(max(0, values.volumeTotalCapacity ?? 0))
        let free: UInt64
        if let important = values.volumeAvailableCapacityForImportantUsage {
            free = UInt64(max(0, important))
        } else {
            free = UInt64(max(0, values.volumeAvailableCapacity ?? 0))
        }
        return DiskMetrics(totalBytes: total, freeBytes: free)
    }

    public func sampleBattery() -> BatteryMetrics {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef],
              !list.isEmpty else {
            return .acOnly
        }

        for source in list {
            guard let desc = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  let type = desc[kIOPSTypeKey as String] as? String,
                  type == (kIOPSInternalBatteryType as String) else {
                continue
            }

            let capacity = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 100
            let isCharging = desc[kIOPSIsChargingKey as String] as? Bool ?? false
            let powerState = desc[kIOPSPowerSourceStateKey as String] as? String ?? ""
            let isPluggedIn = powerState == (kIOPSACPowerValue as String)

            return BatteryMetrics(
                hasBattery: true,
                percent: max(0, min(100, capacity)),
                isCharging: isCharging,
                isPluggedIn: isPluggedIn
            )
        }

        return .acOnly
    }

    public func sampleLoadAverage() -> (Double, Double, Double) {
        var averages = [Double](repeating: 0, count: 3)
        if getloadavg(&averages, 3) == 3 {
            return (averages[0], averages[1], averages[2])
        }
        return (0, 0, 0)
    }
}

