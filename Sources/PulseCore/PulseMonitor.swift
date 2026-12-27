import Combine
import Foundation

@MainActor
public final class PulseMonitor: ObservableObject {
    public static let maxHistoryPoints = 48

    @Published public private(set) var cpu: CPUMetrics = .zero
    @Published public private(set) var memory: MemoryMetrics = .zero
    @Published public private(set) var network: NetworkMetrics = .zero
    @Published public private(set) var disk: DiskMetrics = .zero
    @Published public private(set) var battery: BatteryMetrics = .acOnly
    @Published public private(set) var uptimeSeconds: TimeInterval = 0
    @Published public private(set) var loadAverage: (Double, Double, Double) = (0, 0, 0)

    @Published public private(set) var cpuHistory: [Double] = Array(repeating: 0, count: maxHistoryPoints)
    @Published public private(set) var memoryHistory: [Double] = Array(repeating: 0, count: maxHistoryPoints)
    @Published public private(set) var netDownHistory: [Double] = Array(repeating: 0, count: maxHistoryPoints)
    @Published public private(set) var historyVersion: Int = 0

    @Published public var selectedRange: HistoryRange = .live

    @Published public var showCPUInMenuBar: Bool {
        didSet { defaults.set(showCPUInMenuBar, forKey: Keys.showCPU) }
    }
    @Published public var showMemoryInMenuBar: Bool {
        didSet { defaults.set(showMemoryInMenuBar, forKey: Keys.showMemory) }
    }
    @Published public var showNetworkInMenuBar: Bool {
        didSet { defaults.set(showNetworkInMenuBar, forKey: Keys.showNetwork) }
    }
    @Published public var showBatteryInMenuBar: Bool {
        didSet { defaults.set(showBatteryInMenuBar, forKey: Keys.showBattery) }
    }

    public let historyStore: TelemetryHistoryStore

    private let sampler = TelemetrySampler()
    private let defaults: UserDefaults
    private var pollTask: Task<Void, Never>?
    private var tickCount = 0
    private var lastPersistedDate: Date?

    // Minute-level rolling accumulators for smooth persisted logs
    private var accCPU: Double = 0
    private var accMemPct: Double = 0
    private var accMemGB: Double = 0
    private var accNetDown: Double = 0
    private var accNetUp: Double = 0
    private var accSamples: Int = 0

    private enum Keys {
        static let showCPU = "pulsebar.menu.cpu"
        static let showMemory = "pulsebar.menu.memory"
        static let showNetwork = "pulsebar.menu.network"
        static let showBattery = "pulsebar.menu.battery"
    }

    public init(
        defaults: UserDefaults = .standard,
        historyStore: TelemetryHistoryStore = TelemetryHistoryStore(),
        startPolling: Bool = true
    ) {
        self.defaults = defaults
        self.historyStore = historyStore
        self.showCPUInMenuBar = defaults.object(forKey: Keys.showCPU) as? Bool ?? true
        self.showMemoryInMenuBar = defaults.object(forKey: Keys.showMemory) as? Bool ?? true
        self.showNetworkInMenuBar = defaults.object(forKey: Keys.showNetwork) as? Bool ?? false
        self.showBatteryInMenuBar = defaults.object(forKey: Keys.showBattery) as? Bool ?? false

        sampleNow()
        if startPolling {
            beginPolling()
        }
    }

    public var cpuWindowSummary: MetricWindowSummary {
        _ = historyVersion
        return historyStore.summarize(range: selectedRange) { $0.cpuPercent }
    }

    public var memoryWindowSummary: MetricWindowSummary {
        _ = historyVersion
        return historyStore.summarize(range: selectedRange) { $0.memoryPercent }
    }

    public var netDownWindowSummary: MetricWindowSummary {
        _ = historyVersion
        return historyStore.summarize(range: selectedRange) { $0.netDownBytesPerSec }
    }

    public var totalStoredSamples: Int {
        _ = historyVersion
        return historyStore.entries.count
    }

    public func exportCSV(for range: HistoryRange? = nil) -> String {
        let target = range ?? (selectedRange == .live ? .day24h : selectedRange)
        return historyStore.exportCSV(for: target)
    }

    public func exportJSON(for range: HistoryRange? = nil) -> Data {
        let target = range ?? (selectedRange == .live ? .day24h : selectedRange)
        return historyStore.exportJSON(for: target)
    }

    public func sampleNow() {
        tickCount += 1
        let now = Date()
        cpu = sampler.sampleCPU()
        memory = sampler.sampleMemory()
        network = sampler.sampleNetwork(now: now)
        uptimeSeconds = ProcessInfo.processInfo.systemUptime
        loadAverage = sampler.sampleLoadAverage()

        if tickCount == 1 || tickCount % 5 == 0 {
            disk = sampler.sampleDisk()
            battery = sampler.sampleBattery()
        }

        append(&cpuHistory, value: cpu.totalPercent)
        append(&memoryHistory, value: memory.usedPercent)
        append(&netDownHistory, value: network.downloadBytesPerSec)

        // Accumulate for 1-minute persistent snapshots (and persist immediately on tick 2 so fresh installs have data right away)
        accCPU += cpu.totalPercent
        accMemPct += memory.usedPercent
        accMemGB += Double(memory.usedBytes) / 1_073_741_824.0
        accNetDown += network.downloadBytesPerSec
        accNetUp += network.uploadBytesPerSec
        accSamples += 1

        let shouldPersistFirst = lastPersistedDate == nil && tickCount >= 2
        let shouldPersistInterval = lastPersistedDate.map { now.timeIntervalSince($0) >= 60 } ?? false

        if (shouldPersistFirst || shouldPersistInterval) && accSamples > 0 {
            let count = Double(accSamples)
            let entry = TelemetryLogEntry(
                timestamp: now,
                cpuPercent: accCPU / count,
                memoryPercent: accMemPct / count,
                memoryUsedGB: accMemGB / count,
                netDownBytesPerSec: accNetDown / count,
                netUpBytesPerSec: accNetUp / count,
                diskUsedPercent: disk.usedPercent,
                batteryPercent: battery.percent,
                load1m: loadAverage.0
            )
            historyStore.append(entry)
            historyVersion += 1
            lastPersistedDate = now

            accCPU = 0
            accMemPct = 0
            accMemGB = 0
            accNetDown = 0
            accNetUp = 0
            accSamples = 0
        }
    }

    private func append(_ buffer: inout [Double], value: Double) {
        buffer.append(value)
        if buffer.count > Self.maxHistoryPoints {
            buffer.removeFirst(buffer.count - Self.maxHistoryPoints)
        }
    }

    private func beginPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(1500))
                guard !Task.isCancelled else { break }
                self?.sampleNow()
            }
        }
    }
}
