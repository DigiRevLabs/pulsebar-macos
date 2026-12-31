import AppKit
import SwiftUI

enum PulseTheme {
    static let background = Color(red: 0.035, green: 0.035, blue: 0.043)  // #09090B
    static let surface = Color(red: 0.067, green: 0.067, blue: 0.078)     // #111114
    static let border = Color.white.opacity(0.08)
    static let textPrimary = Color(red: 0.980, green: 0.980, blue: 0.980) // #FAFAFA
    static let textMuted = Color(red: 0.631, green: 0.631, blue: 0.667)   // #A1A1AA

    static let cpuCyan = Color(red: 0.133, green: 0.827, blue: 0.933)     // #22D3EE
    static let memViolet = Color(red: 0.608, green: 0.541, blue: 0.984)   // #9B8AFB
    static let netEmerald = Color(red: 0.204, green: 0.827, blue: 0.600)  // #34D399
    static let diskAmber = Color(red: 0.898, green: 0.643, blue: 0.263)   // #E5A443
    static let alertRed = Color(red: 0.973, green: 0.443, blue: 0.443)    // #F87171
}

struct SparklineChart: View {
    let values: [Double]
    let maxValue: Double?
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            guard values.count >= 2 else { return }
            let ceiling = max(maxValue ?? (values.max() ?? 1), 1)
            let stepX = size.width / CGFloat(values.count - 1)

            var linePath = Path()
            for (index, raw) in values.enumerated() {
                let x = CGFloat(index) * stepX
                let clamped = min(ceiling, max(0, raw))
                let y = size.height - (CGFloat(clamped / ceiling) * (size.height - 4)) - 2
                if index == 0 {
                    linePath.move(to: CGPoint(x: x, y: y))
                } else {
                    linePath.addLine(to: CGPoint(x: x, y: y))
                }
            }

            var fillPath = linePath
            fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
            fillPath.addLine(to: CGPoint(x: 0, y: size.height))
            fillPath.closeSubpath()

            ctx.fill(
                fillPath,
                with: .linearGradient(
                    Gradient(colors: [color.opacity(0.28), color.opacity(0.0)]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )

            ctx.stroke(
                linePath,
                with: .color(color),
                style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
            )
        }
    }
}

struct HistoryBarChart: View {
    let buckets: [Double]
    let maxValue: Double?
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            let count = max(buckets.count, 1)
            let ceiling = max(maxValue ?? (buckets.max() ?? 1), 1)
            let gap: CGFloat = 2
            let totalGap = gap * CGFloat(max(0, count - 1))
            let barW = max(2, (size.width - totalGap) / CGFloat(count))

            for (index, raw) in buckets.enumerated() {
                let x = CGFloat(index) * (barW + gap)
                let clamped = min(ceiling, max(0, raw))
                let ratio = CGFloat(clamped / ceiling)
                let h = clamped > 0 ? max(3, ratio * (size.height - 2)) : 2
                let rect = CGRect(x: x, y: size.height - h, width: barW, height: h)
                let path = Path(roundedRect: rect, cornerRadius: min(2, barW / 2))
                ctx.fill(
                    path,
                    with: .color(clamped > 0 ? color.opacity(0.85) : Color.white.opacity(0.08))
                )
            }
        }
    }
}

struct WindowConfigurator: NSViewRepresentable {
    let isFloating: Bool

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { apply(to: view.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { apply(to: nsView.window) }
    }

    private func apply(to window: NSWindow?) {
        guard let window else { return }
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = NSColor(red: 0.035, green: 0.035, blue: 0.043, alpha: 1.0)
        window.level = isFloating ? .floating : .normal
        window.collectionBehavior.insert(.moveToActiveSpace)
    }
}

