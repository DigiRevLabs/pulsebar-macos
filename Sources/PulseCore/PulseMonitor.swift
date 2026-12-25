import Foundation
import Observation

@MainActor
@Observable
public final class PulseMonitor {
    public static let maxHistoryPoints = 48

    public private(set) var cpu: CPUMetrics = .zero
    public private(set) var memory: MemoryMetrics = .zero
    public private(set) var network: NetworkMetrics = .zero
    public private(set) var disk: DiskMetrics = .zero
    public private(set) var battery: BatteryMetrics = .acOnly
    public private(set) var uptimeSeconds: TimeInterval = 0
    public private(set) var loadAverage: (Double, Double, Double) = (0, 0, 0)

    public private(set) var cpuHistory: [Double] = Array(repeating: 0, count: maxHistoryPoints)
    public private(set) var memoryHistory: [Double] = Array(repeating: 0, count: maxHistoryPoints)
    public private(set) var netDownHistory: [Double] = Array(repeating: 0, count: maxHistoryPoints)

    public var showCPUInMenuBar: Bool {
        didSet { defaults.set(showCPUInMenuBar, forKey: Keys.showCPU) }
    }
    public var showMemoryInMenuBar: Bool {
        didSet { defaults.set(showMemoryInMenuBar, forKey: Keys.showMemory) }
    }
    public var showNetworkInMenuBar: Bool {
        didSet { defaults.set(showNetworkInMenuBar, forKey: Keys.showNetwork) }
    }
    public var showBatteryInMenuBar: Bool {
        didSet { defaults.set(showBatteryInMenuBar, forKey: Keys.showBattery) }
    }

    private let sampler = TelemetrySampler()
    private let defaults: UserDefaults
    private var pollTask: Task<Void, Never>?
    private var tickCount = 0

    private enum Keys {
        static let showCPU = "pulsebar.menu.cpu"
        static let showMemory = "pulsebar.menu.memory"
        static let showNetwork = "pulsebar.menu.network"
        static let showBattery = "pulsebar.menu.battery"
    }

    public init(defaults: UserDefaults = .standard, startPolling: Bool = true) {
        self.defaults = defaults
        self.showCPUInMenuBar = defaults.object(forKey: Keys.showCPU) as? Bool ?? true
        self.showMemoryInMenuBar = defaults.object(forKey: Keys.showMemory) as? Bool ?? true
        self.showNetworkInMenuBar = defaults.object(forKey: Keys.showNetwork) as? Bool ?? false
        self.showBatteryInMenuBar = defaults.object(forKey: Keys.showBattery) as? Bool ?? false

        sampleNow()
        if startPolling {
            beginPolling()
        }
    }

    public func sampleNow() {
        tickCount += 1
        cpu = sampler.sampleCPU()
        memory = sampler.sampleMemory()
        network = sampler.sampleNetwork()
        uptimeSeconds = ProcessInfo.processInfo.systemUptime
        loadAverage = sampler.sampleLoadAverage()

        // Disk & battery change slowly — refresh every 5 ticks (and first tick)
        if tickCount == 1 || tickCount % 5 == 0 {
            disk = sampler.sampleDisk()
            battery = sampler.sampleBattery()
        }

        append(&cpuHistory, value: cpu.totalPercent)
        append(&memoryHistory, value: memory.usedPercent)
        append(&netDownHistory, value: network.downloadBytesPerSec)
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

