import Foundation
import Testing
@testable import PulseCore

struct PulseCoreTests {
    @Test func formatsRatesCleanly() {
        #expect(PulseFormatters.formatRate(512) == "512 B/s")
        #expect(PulseFormatters.formatRate(20_480) == "20 KB/s")
        #expect(PulseFormatters.formatRate(5_242_880) == "5.0 MB/s")
    }

    @Test func formatsUptimeCleanly() {
        #expect(PulseFormatters.formatUptime(900) == "15m")
        #expect(PulseFormatters.formatUptime(7_380) == "2h 3m")
        #expect(PulseFormatters.formatUptime(90_060) == "1d 1h 1m")
    }

    @Test func samplerReturnsValidHardwareValues() {
        let sampler = TelemetrySampler()
        let mem = sampler.sampleMemory()
        let disk = sampler.sampleDisk()
        #expect(mem.totalBytes > 0)
        #expect(mem.usedPercent >= 0 && mem.usedPercent <= 100)
        #expect(disk.totalBytes > 0)
    }

    @Test func historyStorePersistsAggregatesAndExports() {
        let tempFile = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("pulsebar-test-\(UUID().uuidString).jsonl")
        defer { try? FileManager.default.removeItem(at: tempFile) }

        let now = Date()
        let store = TelemetryHistoryStore(fileURL: tempFile)
        store.append(TelemetryLogEntry(
            timestamp: now.addingTimeInterval(-3600),
            cpuPercent: 20,
            memoryPercent: 50,
            memoryUsedGB: 8.0,
            netDownBytesPerSec: 1024,
            netUpBytesPerSec: 512,
            diskUsedPercent: 40,
            batteryPercent: 90,
            load1m: 1.2
        ))
        store.append(TelemetryLogEntry(
            timestamp: now.addingTimeInterval(-600),
            cpuPercent: 60,
            memoryPercent: 70,
            memoryUsedGB: 11.2,
            netDownBytesPerSec: 4096,
            netUpBytesPerSec: 1024,
            diskUsedPercent: 40,
            batteryPercent: 88,
            load1m: 2.1
        ))

        // Reload from disk to verify JSONL persistence
        let reloaded = TelemetryHistoryStore(fileURL: tempFile)
        #expect(reloaded.entries.count == 2)

        let summary = reloaded.summarize(range: .day24h, bucketCount: 24, now: now) { $0.cpuPercent }
        #expect(summary.sampleCount == 2)
        #expect(summary.average == 40)
        #expect(summary.peak == 60)
        #expect(summary.buckets.count == 24)

        let csv = reloaded.exportCSV(for: .day24h, now: now)
        #expect(csv.contains("timestamp_iso,cpu_percent"))
        #expect(csv.contains("20.00"))
        #expect(csv.contains("60.00"))

        let jsonData = reloaded.exportJSON(for: .day24h, now: now)
        let jsonString = String(data: jsonData, encoding: .utf8) ?? ""
        #expect(jsonString.contains("\"cpuPercent\""))
    }
}
