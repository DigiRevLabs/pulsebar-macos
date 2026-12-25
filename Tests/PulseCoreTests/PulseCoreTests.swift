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
}

