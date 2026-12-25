import AppKit
import SwiftUI
import PulseCore

struct PulseHUDView: View {
    @Bindable var monitor: PulseMonitor
    let isWindowMode: Bool
    var isFloating: Binding<Bool>? = nil
    var onOpenMainWindow: (() -> Void)? = nil

    @State private var showCustomize = false

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [PulseTheme.cpuCyan.opacity(0.11), Color.clear],
                center: .top,
                startRadius: 10,
                endRadius: 260
            )
            .ignoresSafeArea()

            VStack(spacing: 12) {
                headerRow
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
        .frame(width: 368)
        .background(PulseTheme.background)
        .foregroundStyle(PulseTheme.textPrimary)
        .animation(.snappy(duration: 0.2), value: showCustomize)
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

    private var cpuCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("CPU", systemImage: "cpu")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(PulseTheme.cpuCyan)
                Spacer()
                Text(String(format: "Usr %.0f%% • Sys %.0f%%", monitor.cpu.userPercent, monitor.cpu.systemPercent))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(PulseTheme.textMuted)
                Text(String(format: "%.0f%%", monitor.cpu.totalPercent))
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .monospacedDigit()
            }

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
        }
        .padding(12)
        .background(PulseTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PulseTheme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var memoryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("MEMORY", systemImage: "memorychip")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(PulseTheme.memViolet)
                Spacer()
                Text("\(PulseFormatters.formatGigabytes(monitor.memory.usedBytes)) / \(PulseFormatters.formatGigabytes(monitor.memory.totalBytes))")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(PulseTheme.textMuted)
                Text(String(format: "%.0f%%", monitor.memory.usedPercent))
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .monospacedDigit()
            }

            SparklineChart(values: monitor.memoryHistory, maxValue: 100, color: PulseTheme.memViolet)
                .frame(height: 30)

            HStack(spacing: 12) {
                miniStat("Active", PulseFormatters.formatGigabytes(monitor.memory.activeBytes))
                miniStat("Wired", PulseFormatters.formatGigabytes(monitor.memory.wiredBytes))
                miniStat("Compressed", PulseFormatters.formatGigabytes(monitor.memory.compressedBytes))
            }
        }
        .padding(12)
        .background(PulseTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PulseTheme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var networkCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("NETWORK", systemImage: "network")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(PulseTheme.netEmerald)
                Spacer()
                Text("↓ \(PulseFormatters.formatRate(monitor.network.downloadBytesPerSec))")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(PulseTheme.netEmerald)
                    .monospacedDigit()
                Text("↑ \(PulseFormatters.formatRate(monitor.network.uploadBytesPerSec))")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(PulseTheme.diskAmber)
                    .monospacedDigit()
            }

            SparklineChart(values: monitor.netDownHistory, maxValue: nil, color: PulseTheme.netEmerald)
                .frame(height: 28)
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
            Text(String(format: "Load %.2f • %.2f • %.2f", monitor.loadAverage.0, monitor.loadAverage.1, monitor.loadAverage.2))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(PulseTheme.textMuted)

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
}

