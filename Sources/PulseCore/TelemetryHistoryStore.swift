import Foundation

public enum HistoryRange: String, CaseIterable, Identifiable, Sendable {
    case live = "Live"
    case day24h = "24H"
    case week7d = "7D"
    case month30d = "30D"

    public var id: String { rawValue }

    public var timeInterval: TimeInterval? {
        switch self {
        case .live: return nil
        case .day24h: return 24 * 3600
        case .week7d: return 7 * 24 * 3600
        case .month30d: return 30 * 24 * 3600
        }
    }

    public var fileSlug: String {
        switch self {
        case .live: return "live"
        case .day24h: return "24h"
        case .week7d: return "7d"
        case .month30d: return "30d"
        }
    }
}

public struct TelemetryLogEntry: Codable, Equatable, Sendable {
    public let timestamp: Date
    public let cpuPercent: Double
    public let memoryPercent: Double
    public let memoryUsedGB: Double
    public let netDownBytesPerSec: Double
    public let netUpBytesPerSec: Double
    public let diskUsedPercent: Double
    public let batteryPercent: Int
    public let load1m: Double

    public init(
        timestamp: Date,
        cpuPercent: Double,
        memoryPercent: Double,
        memoryUsedGB: Double,
        netDownBytesPerSec: Double,
        netUpBytesPerSec: Double,
        diskUsedPercent: Double,
        batteryPercent: Int,
        load1m: Double
    ) {
        self.timestamp = timestamp
        self.cpuPercent = cpuPercent
        self.memoryPercent = memoryPercent
        self.memoryUsedGB = memoryUsedGB
        self.netDownBytesPerSec = netDownBytesPerSec
        self.netUpBytesPerSec = netUpBytesPerSec
        self.diskUsedPercent = diskUsedPercent
        self.batteryPercent = batteryPercent
        self.load1m = load1m
    }
}

public struct MetricWindowSummary: Equatable, Sendable {
    public let buckets: [Double]
    public let average: Double
    public let peak: Double
    public let sampleCount: Int

    public static let empty = MetricWindowSummary(buckets: [], average: 0, peak: 0, sampleCount: 0)
}

public final class TelemetryHistoryStore {
    public static let maxRetentionSeconds: TimeInterval = 30 * 24 * 3600

    public let fileURL: URL
    public private(set) var entries: [TelemetryLogEntry] = []

    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            let dir = appSupport
                .appendingPathComponent("DigiRevLabs", isDirectory: true)
                .appendingPathComponent("PulseBar", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.fileURL = dir.appendingPathComponent("telemetry-history.jsonl")
        }

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        loadFromDisk()
    }

    public func append(_ entry: TelemetryLogEntry) {
        entries.append(entry)
        appendLineToDisk(entry)

        // Prune entries older than 30 days periodically
        if entries.count % 60 == 0 {
            pruneOldEntries(referenceDate: entry.timestamp)
        }
    }

    public func entries(for range: HistoryRange, now: Date = Date()) -> [TelemetryLogEntry] {
        guard let window = range.timeInterval else { return entries }
        let cutoff = now.addingTimeInterval(-window)
        return entries.filter { $0.timestamp >= cutoff }
    }

    public func summarize(
        range: HistoryRange,
        bucketCount: Int = 36,
        now: Date = Date(),
        extract: (TelemetryLogEntry) -> Double
    ) -> MetricWindowSummary {
        let slice = entries(for: range, now: now)
        guard !slice.isEmpty else { return .empty }

        let values = slice.map(extract)
        let avg = values.reduce(0, +) / Double(values.count)
        let peak = values.max() ?? 0

        guard let window = range.timeInterval, bucketCount > 1 else {
            return MetricWindowSummary(buckets: values, average: avg, peak: peak, sampleCount: values.count)
        }

        let start = now.addingTimeInterval(-window)
        let bucketWidth = window / Double(bucketCount)
        var sums = Array(repeating: 0.0, count: bucketCount)
        var counts = Array(repeating: 0, count: bucketCount)

        for entry in slice {
            let offset = entry.timestamp.timeIntervalSince(start)
            let rawIdx = Int(offset / bucketWidth)
            let idx = min(bucketCount - 1, max(0, rawIdx))
            sums[idx] += extract(entry)
            counts[idx] += 1
        }

        let buckets = (0..<bucketCount).map { i in
            counts[i] > 0 ? sums[i] / Double(counts[i]) : 0.0
        }

        return MetricWindowSummary(
            buckets: buckets,
            average: avg,
            peak: peak,
            sampleCount: slice.count
        )
    }

    public func exportCSV(for range: HistoryRange, now: Date = Date()) -> String {
        let iso = ISO8601DateFormatter()
        var lines: [String] = [
            "timestamp_iso,cpu_percent,memory_percent,memory_used_gb,net_down_bps,net_up_bps,disk_used_percent,battery_percent,load_1m"
        ]
        for e in entries(for: range, now: now) {
            let row = String(
                format: "%@,%.2f,%.2f,%.2f,%.0f,%.0f,%.2f,%d,%.2f",
                iso.string(from: e.timestamp),
                e.cpuPercent,
                e.memoryPercent,
                e.memoryUsedGB,
                e.netDownBytesPerSec,
                e.netUpBytesPerSec,
                e.diskUsedPercent,
                e.batteryPercent,
                e.load1m
            )
            lines.append(row)
        }
        return lines.joined(separator: "\n") + "\n"
    }

    public func exportJSON(for range: HistoryRange, now: Date = Date()) -> Data {
        let pretty = JSONEncoder()
        pretty.dateEncodingStrategy = .iso8601
        pretty.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? pretty.encode(entries(for: range, now: now))) ?? Data("[]".utf8)
    }

    public func pruneOldEntries(referenceDate: Date = Date()) {
        let cutoff = referenceDate.addingTimeInterval(-Self.maxRetentionSeconds)
        let originalCount = entries.count
        entries.removeAll { $0.timestamp < cutoff }
        if entries.count != originalCount {
            rewriteDiskFile()
        }
    }

    private func loadFromDisk() {
        guard let data = try? Data(contentsOf: fileURL),
              let content = String(data: data, encoding: .utf8) else {
            return
        }
        let cutoff = Date().addingTimeInterval(-Self.maxRetentionSeconds)
        var loaded: [TelemetryLogEntry] = []
        for line in content.split(separator: "\n") {
            if let lineData = line.data(using: .utf8),
               let entry = try? decoder.decode(TelemetryLogEntry.self, from: lineData),
               entry.timestamp >= cutoff {
                loaded.append(entry)
            }
        }
        entries = loaded
    }

    private func appendLineToDisk(_ entry: TelemetryLogEntry) {
        guard var data = try? encoder.encode(entry) else { return }
        data.append(0x0A) // newline

        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        if FileManager.default.fileExists(atPath: fileURL.path) {
            if let handle = try? FileHandle(forWritingTo: fileURL) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            }
        } else {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    private func rewriteDiskFile() {
        var buffer = Data()
        for entry in entries {
            if let data = try? encoder.encode(entry) {
                buffer.append(data)
                buffer.append(0x0A)
            }
        }
        try? buffer.write(to: fileURL, options: .atomic)
    }
}

