import SwiftUI
import PulseCore

struct MenuBarStatusView: View {
    @ObservedObject var monitor: PulseMonitor

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "waveform.path.ecg")
                .symbolRenderingMode(.hierarchical)

            if !summaryText.isEmpty {
                Text(summaryText)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .monospacedDigit()
            }
        }
    }

    private var summaryText: String {
        var parts: [String] = []
        if monitor.showCPUInMenuBar {
            parts.append(String(format: "CPU %2.0f%%", monitor.cpu.totalPercent))
        }
        if monitor.showMemoryInMenuBar {
            parts.append(String(format: "RAM %2.0f%%", monitor.memory.usedPercent))
        }
        if monitor.showNetworkInMenuBar {
            parts.append("↓\(PulseFormatters.formatCompactRate(monitor.network.downloadBytesPerSec))")
        }
        if monitor.showBatteryInMenuBar && monitor.battery.hasBattery {
            parts.append("\(monitor.battery.percent)%")
        }
        return parts.joined(separator: "  ")
    }
}

