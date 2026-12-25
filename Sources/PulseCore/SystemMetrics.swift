import Foundation

public struct CPUMetrics: Equatable, Sendable {
    public let totalPercent: Double
    public let userPercent: Double
    public let systemPercent: Double
    public let coreCount: Int
    public let perCorePercents: [Double]

    public static let zero = CPUMetrics(
        totalPercent: 0,
        userPercent: 0,
        systemPercent: 0,
        coreCount: ProcessInfo.processInfo.processorCount,
        perCorePercents: []
    )
}

public struct MemoryMetrics: Equatable, Sendable {
    public let totalBytes: UInt64
    public let usedBytes: UInt64
    public let activeBytes: UInt64
    public let wiredBytes: UInt64
    public let compressedBytes: UInt64

    public var usedPercent: Double {
        guard totalBytes > 0 else { return 0 }
        return min(100, max(0, (Double(usedBytes) / Double(totalBytes)) * 100.0))
    }

    public static let zero = MemoryMetrics(
        totalBytes: ProcessInfo.processInfo.physicalMemory,
        usedBytes: 0,
        activeBytes: 0,
        wiredBytes: 0,
        compressedBytes: 0
    )
}

public struct NetworkMetrics: Equatable, Sendable {
    public let downloadBytesPerSec: Double
    public let uploadBytesPerSec: Double
    public let totalReceivedBytes: UInt64
    public let totalSentBytes: UInt64

    public static let zero = NetworkMetrics(
        downloadBytesPerSec: 0,
        uploadBytesPerSec: 0,
        totalReceivedBytes: 0,
        totalSentBytes: 0
    )
}

public struct DiskMetrics: Equatable, Sendable {
    public let totalBytes: UInt64
    public let freeBytes: UInt64

    public var usedBytes: UInt64 {
        totalBytes > freeBytes ? totalBytes - freeBytes : 0
    }

    public var usedPercent: Double {
        guard totalBytes > 0 else { return 0 }
        return min(100, max(0, (Double(usedBytes) / Double(totalBytes)) * 100.0))
    }

    public static let zero = DiskMetrics(totalBytes: 0, freeBytes: 0)
}

public struct BatteryMetrics: Equatable, Sendable {
    public let hasBattery: Bool
    public let percent: Int
    public let isCharging: Bool
    public let isPluggedIn: Bool

    public static let acOnly = BatteryMetrics(
        hasBattery: false,
        percent: 100,
        isCharging: false,
        isPluggedIn: true
    )
}

public enum PulseFormatters {
    public static func formatGigabytes(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824.0
        if gb >= 100 {
            return String(format: "%.0f GB", gb)
        }
        return String(format: "%.1f GB", gb)
    }

    public static func formatRate(_ bytesPerSec: Double) -> String {
        let clamped = max(0, bytesPerSec)
        if clamped >= 1_048_576 {
            return String(format: "%.1f MB/s", clamped / 1_048_576.0)
        }
        if clamped >= 1024 {
            return String(format: "%.0f KB/s", clamped / 1024.0)
        }
        return String(format: "%.0f B/s", clamped)
    }

    public static func formatCompactRate(_ bytesPerSec: Double) -> String {
        let clamped = max(0, bytesPerSec)
        if clamped >= 1_048_576 {
            return String(format: "%.1fM", clamped / 1_048_576.0)
        }
        if clamped >= 1024 {
            return String(format: "%.0fK", clamped / 1024.0)
        }
        return "0K"
    }

    public static func formatUptime(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let days = total / 86_400
        let hours = (total % 86_400) / 3600
        let mins = (total % 3600) / 60
        if days > 0 {
            return "\(days)d \(hours)h \(mins)m"
        }
        if hours > 0 {
            return "\(hours)h \(mins)m"
        }
        return "\(mins)m"
    }
}

