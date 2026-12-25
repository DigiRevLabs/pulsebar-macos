import SwiftUI

struct WelcomeView: View {
    let onContinue: () -> Void

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [PulseTheme.cpuCyan.opacity(0.18), Color.clear],
                center: .top,
                startRadius: 10,
                endRadius: 240
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(PulseTheme.cpuCyan.opacity(0.14))
                        .frame(width: 64, height: 64)
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(PulseTheme.cpuCyan)
                        .shadow(color: PulseTheme.cpuCyan.opacity(0.6), radius: 8)
                }
                .padding(.top, 6)

                VStack(spacing: 6) {
                    Text("Welcome to PulseBar")
                        .font(.system(size: 19, weight: .bold))
                    Text("OPEN-SOURCE MACOS TELEMETRY • DIGIREVLABS")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundStyle(PulseTheme.cpuCyan)
                }

                VStack(alignment: .leading, spacing: 11) {
                    row(
                        icon: "menubar.arrow.up.rectangle",
                        title: "Live stats in your top menu bar",
                        subtitle: "Look at your top-right toolbar—CPU and RAM percentages update live. Click them anytime to open the full HUD."
                    )
                    row(
                        icon: "cpu",
                        title: "Real kernel telemetry",
                        subtitle: "Per-core CPU, memory breakdown, live network throughput, disk usage, battery, and load average—under 1% overhead."
                    )
                    row(
                        icon: "lock.shield",
                        title: "100% open source, zero telemetry",
                        subtitle: "No accounts, no license keys, no background trackers. Pin the HUD on top or customize your menu bar toggles."
                    )
                }
                .padding(14)
                .background(PulseTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(PulseTheme.border, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button(action: onContinue) {
                    HStack(spacing: 6) {
                        Text("Open Telemetry HUD")
                            .font(.system(size: 13, weight: .semibold))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(PulseTheme.cpuCyan)
                    .foregroundStyle(Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .shadow(color: PulseTheme.cpuCyan.opacity(0.28), radius: 10, y: 3)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.return, modifiers: [])
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 20)
        }
        .frame(width: 368)
        .background(PulseTheme.background)
        .foregroundStyle(PulseTheme.textPrimary)
    }

    private func row(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(PulseTheme.cpuCyan)
                .frame(width: 24, height: 24)
                .background(PulseTheme.cpuCyan.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(PulseTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

