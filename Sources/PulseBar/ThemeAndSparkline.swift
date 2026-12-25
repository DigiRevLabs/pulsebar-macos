import AppKit
import SwiftUI

enum PulseTheme {
    static let background = Color(red: 0.043, green: 0.055, blue: 0.078)
    static let surface = Color(red: 0.078, green: 0.098, blue: 0.137)
    static let border = Color.white.opacity(0.09)
    static let textPrimary = Color(red: 0.949, green: 0.961, blue: 0.980)
    static let textMuted = Color(red: 0.569, green: 0.620, blue: 0.706)

    static let cpuCyan = Color(red: 0.0, green: 0.898, blue: 1.0)
    static let memViolet = Color(red: 0.659, green: 0.333, blue: 0.969)
    static let netEmerald = Color(red: 0.063, green: 0.725, blue: 0.506)
    static let diskAmber = Color(red: 0.961, green: 0.620, blue: 0.043)
    static let alertRed = Color(red: 0.937, green: 0.267, blue: 0.267)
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
        window.backgroundColor = NSColor(red: 0.043, green: 0.055, blue: 0.078, alpha: 1.0)
        window.level = isFloating ? .floating : .normal
        window.collectionBehavior.insert(.moveToActiveSpace)
    }
}

