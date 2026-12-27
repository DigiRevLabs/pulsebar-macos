import AppKit
import SwiftUI
import UniformTypeIdentifiers
import PulseCore

struct PulseHUDView: View {
    @ObservedObject var monitor: PulseMonitor
    let isWindowMode: Bool
    var isFloating: Binding<Bool>? = nil
    var onOpenMainWindow: (() -> Void)? = nil

    @State private var showCustomize = false
    @State private var exportNotice: String?

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [PulseTheme.cpuCyan.opacity(0.11), Color.clear],
                center: .top,
                startRadius: 10,
                endRadius: 260
            )
            .ignoresSafeArea()

            VStack(spacing: 11) {
                headerRow
                rangeSwitcherRow
                cpuCard
                memoryCard
                networkCard
                diskAndBatteryRow
                if showCustomize {
                    customizePanel
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                footerRow
            }
            .padding(.horizontal, 16)
            .padding(.top, isWindowMode ? 10 : 16)
            .padding(.bottom, 16)
        }
        .frame(width: 376)
        .background(PulseTheme.background)
        .foregroundStyle(PulseTheme.textPrimary)
        .animation(.easeOut(duration: 0.2), value: showCustomize)
        .animation(.easeOut(duration: 0.18), value: monitor.selectedRange)
    }

    private var headerRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(PulseTheme.cpuCyan)
                VStack(alignment: .leading, spacing: 1) {
                    Text("PULSEBAR")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(1.6)
                        .foregroundStyle(PulseTheme.textPrimary.opacity(0.92))
                    Link("by DigiRevLabs", destination: URL(string: "https://digirevlabs.com")!)
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundStyle(PulseTheme.cpuCyan.opacity(0.85))
                }
            }

            Spacer()

            Text("UP \(PulseFormatters.formatUptime(monitor.uptimeSeconds))")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(PulseTheme.textMuted)

            if isWindowMode, let isFloating {
                Button {
                    isFloating.wrappedValue.toggle()
                } label: {
                    Image(systemName: isFloating.wrappedValue ? "pin.fill" : "pin")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isFloating.wrappedValue ? PulseTheme.cpuCyan : PulseTheme.textMuted)
                        .frame(width: 24, height: 24)
                        .background(isFloating.wrappedValue ? PulseTheme.cpuCyan.opacity(0.14) : Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(isFloating.wrappedValue ? "Unpin HUD" : "Pin HUD on top")
            } else if let onOpenMainWindow {
                Button(action: onOpenMainWindow) {
                    Image(systemName: "macwindow")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(PulseTheme.textMuted)
                        .frame(width: 24, height: 24)
                        .background(Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("Open PulseBar window")
            }
        }
    }

    private var rangeSwitcherRow: some View {
        HStack(spacing: 6) {
            HStack(spacing: 3) {
                ForEach(HistoryRange.allCases) { range in
                    let isSelected = monitor.selectedRange == range
                    Button {
                        monitor.selectedRange = range
                    } label: {
                        Text(range.rawValue)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(isSelected ? PulseTheme.cpuCyan.opacity(0.18) : Color.clear)
                            .foregroundStyle(isSelected ? PulseTheme.cpuCyan : PulseTheme.textMuted)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(PulseTheme.surface)
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(PulseTheme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            Spacer()

            Menu {
                Button("Export CSV (\(exportRangeLabel))") {
                    exportLogs(format: .csv)
                }
                Button("Export JSON (\(exportRangeLabel))") {
                    exportLogs(format: .json)
                }
                Divider()
                Button("Export Full 30-Day CSV") {
                    exportLogs(format: .csv, forcedRange: .month30d)
                }
                Button("Export Full 30-Day JSON") {
                    exportLogs(format: .json, forcedRange: .month30d)
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Export")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                }
                .foregroundStyle(PulseTheme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(PulseTheme.surface)
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(PulseTheme.border, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Export telemetry logs as CSV or JSON")
        }
    }

    private var exportRangeLabel: String {
        monitor.selectedRange == .live ? "24H" : monitor.selectedRange.rawValue
    }

    private var cpuCard: some View {
        let isLive = monitor.selectedRange == .live
        let summary = monitor.cpuWindowSummary

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("CPU", systemImage: "cpu")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(PulseTheme.cpuCyan)
                Spacer()
                if isLive {
                    Text(String(format: "Usr %.0f%% • Sys %.0f%%", monitor.cpu.userPercent, monitor.cpu.systemPercent))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(PulseTheme.textMuted)
                    Text(String(format: "%.0f%%", monitor.cpu.totalPercent))
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                } else {
                    Text(String(format: "Avg %.0f%% • Peak %.0f%%", summary.average, summary.peak))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(PulseTheme.textMuted)
                }
            }

            if isLive {
                SparklineChart(values: monitor.cpuHistory, maxValue: 100, color: PulseTheme.cpuCyan)
                    .frame(height: 36)

                if !monitor.cpu.perCorePercents.isEmpty {
                    HStack(spacing: 3) {
                        ForEach(Array(monitor.cpu.perCorePercents.enumerated()), id: \.offset) { _, pct in
                            GeometryReader { geo in
                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(Color.white.opacity(0.07))
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(pct > 80 ? PulseTheme.alertRed : PulseTheme.cpuCyan)
                                        .frame(height: max(2, geo.size.height * CGFloat(pct / 100.0)))
                                }
                            }
                            .frame(height: 14)
                        }
                    }
                }
            } else {
                HistoryBarChart(buckets: summary.buckets, maxValue: 100, color: PulseTheme.cpuCyan)
                    .frame(height: 44)
                Text("\(summary.sampleCount) logged \(summary.sampleCount == 1 ? "minute" : "minutes") in last \(monitor.selectedRange.rawValue)")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(PulseTheme.textMuted)
            }
        }
        .padding(12)
        .background(PulseTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PulseTheme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var memoryCard: some View {
        let isLive = monitor.selectedRange == .live
        let summary = monitor.memoryWindowSummary

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("MEMORY", systemImage: "memorychip")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(PulseTheme.memViolet)
                Spacer()
                if isLive {
                    Text("\(PulseFormatters.formatGigabytes(monitor.memory.usedBytes)) / \(PulseFormatters.formatGigabytes(monitor.memory.totalBytes))")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(PulseTheme.textMuted)
                    Text(String(format: "%.0f%%", monitor.memory.usedPercent))
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                } else {
                    Text(String(format: "Avg %.0f%% • Peak %.0f%%", summary.average, summary.peak))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(PulseTheme.textMuted)
                }
            }

            if isLive {
                SparklineChart(values: monitor.memoryHistory, maxValue: 100, color: PulseTheme.memViolet)
                    .frame(height: 30)

                HStack(spacing: 12) {
                    miniStat("Active", PulseFormatters.formatGigabytes(monitor.memory.activeBytes))
                    miniStat("Wired", PulseFormatters.formatGigabytes(monitor.memory.wiredBytes))
                    miniStat("Compressed", PulseFormatters.formatGigabytes(monitor.memory.compressedBytes))
                }
            } else {
                HistoryBarChart(buckets: summary.buckets, maxValue: 100, color: PulseTheme.memViolet)
                    .frame(height: 38)
            }
        }
        .padding(12)
        .background(PulseTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PulseTheme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var networkCard: some View {
        let isLive = monitor.selectedRange == .live
        let summary = monitor.netDownWindowSummary

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("NETWORK", systemImage: "network")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(PulseTheme.netEmerald)
                Spacer()
                if isLive {
                    Text("↓ \(PulseFormatters.formatRate(monitor.network.downloadBytesPerSec))")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(PulseTheme.netEmerald)
                        .monospacedDigit()
                    Text("↑ \(PulseFormatters.formatRate(monitor.network.uploadBytesPerSec))")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(PulseTheme.diskAmber)
                        .monospacedDigit()
                } else {
                    Text("Avg ↓ \(PulseFormatters.formatRate(summary.average)) • Peak \(PulseFormatters.formatRate(summary.peak))")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(PulseTheme.textMuted)
                }
            }

            if isLive {
                SparklineChart(values: monitor.netDownHistory, maxValue: nil, color: PulseTheme.netEmerald)
                    .frame(height: 28)
            } else {
                HistoryBarChart(buckets: summary.buckets, maxValue: nil, color: PulseTheme.netEmerald)
                    .frame(height: 34)
            }
        }
        .padding(12)
        .background(PulseTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PulseTheme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var diskAndBatteryRow: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("DISK")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(PulseTheme.diskAmber)
                    Spacer()
                    Text(String(format: "%.0f%%", monitor.disk.usedPercent))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(PulseTheme.diskAmber)
                            .frame(width: max(4, geo.size.width * CGFloat(monitor.disk.usedPercent / 100.0)))
                    }
                }
                .frame(height: 5)
                Text("\(PulseFormatters.formatGigabytes(monitor.disk.freeBytes)) free")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(PulseTheme.textMuted)
            }
            .padding(11)
            .frame(maxWidth: .infinity)
            .background(PulseTheme.surface)
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PulseTheme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("POWER")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(PulseTheme.netEmerald)
                    Spacer()
                    Text(monitor.battery.hasBattery ? "\(monitor.battery.percent)%" : "AC")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(monitor.battery.percent < 20 ? PulseTheme.alertRed : PulseTheme.netEmerald)
                            .frame(width: max(4, geo.size.width * CGFloat(Double(monitor.battery.percent) / 100.0)))
                    }
                }
                .frame(height: 5)
                Text(powerSubtitle)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(PulseTheme.textMuted)
            }
            .padding(11)
            .frame(maxWidth: .infinity)
            .background(PulseTheme.surface)
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PulseTheme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private var powerSubtitle: String {
        if !monitor.battery.hasBattery { return "Desktop AC" }
        if monitor.battery.isCharging { return "Charging" }
        if monitor.battery.isPluggedIn { return "Plugged In" }
        return "On Battery"
    }

    private func miniStat(_ label: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(PulseTheme.textMuted)
            Text(value)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
        }
    }

    private var customizePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("MENU BAR ITEMS")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(1.3)
                .foregroundStyle(PulseTheme.textMuted)

            Toggle("Show CPU %", isOn: $monitor.showCPUInMenuBar)
                .toggleStyle(.switch).controlSize(.small).font(.system(size: 12))
            Toggle("Show RAM %", isOn: $monitor.showMemoryInMenuBar)
                .toggleStyle(.switch).controlSize(.small).font(.system(size: 12))
            Toggle("Show Network ↓", isOn: $monitor.showNetworkInMenuBar)
                .toggleStyle(.switch).controlSize(.small).font(.system(size: 12))
            if monitor.battery.hasBattery {
                Toggle("Show Battery %", isOn: $monitor.showBatteryInMenuBar)
                    .toggleStyle(.switch).controlSize(.small).font(.system(size: 12))
            }
        }
        .padding(11)
        .background(PulseTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PulseTheme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var footerRow: some View {
        HStack {
            if let exportNotice {
                Text(exportNotice)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(PulseTheme.netEmerald)
            } else {
                Text(String(format: "Load %.2f • %.2f • %.2f", monitor.loadAverage.0, monitor.loadAverage.1, monitor.loadAverage.2))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(PulseTheme.textMuted)
            }

            Spacer()

            Button {
                showCustomize.toggle()
            } label: {
                Image(systemName: showCustomize ? "slider.horizontal.3" : "gearshape")
                    .font(.system(size: 12))
                    .foregroundStyle(showCustomize ? PulseTheme.cpuCyan : PulseTheme.textMuted)
            }
            .buttonStyle(.plain)
            .help("Customize menu bar items")

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 12))
                    .foregroundStyle(PulseTheme.textMuted)
            }
            .buttonStyle(.plain)
            .padding(.leading, 10)
            .help("Quit PulseBar")
            .keyboardShortcut("q", modifiers: .command)
        }
    }

    private enum ExportFormat {
        case csv
        case json
    }

    private func exportLogs(format: ExportFormat, forcedRange: HistoryRange? = nil) {
        let range = forcedRange ?? (monitor.selectedRange == .live ? .day24h : monitor.selectedRange)
        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.title = "Export PulseBar Telemetry Logs"

        switch format {
        case .csv:
            panel.allowedContentTypes = [.commaSeparatedText]
            panel.nameFieldStringValue = "pulsebar-logs-\(range.fileSlug).csv"
        case .json:
            panel.allowedContentTypes = [.json]
            panel.nameFieldStringValue = "pulsebar-logs-\(range.fileSlug).json"
        }

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let destination = panel.url else { return }

        do {
            switch format {
            case .csv:
                let csv = monitor.exportCSV(for: range)
                try csv.write(to: destination, atomically: true, encoding: .utf8)
            case .json:
                let json = monitor.exportJSON(for: range)
                try json.write(to: destination, options: .atomic)
            }
            let label = "Exported \(destination.lastPathComponent)"
            exportNotice = label
            Task {
                try? await Task.sleep(for: .seconds(2.5))
                if exportNotice == label {
                    exportNotice = nil
                }
            }
        } catch {
            exportNotice = "Export failed"
        }
    }
}
