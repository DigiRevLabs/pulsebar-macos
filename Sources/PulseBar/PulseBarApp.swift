import AppKit
import SwiftUI
import PulseCore

@main
struct PulseBarApp: App {
    @Environment(\.openWindow) private var openWindow
    @AppStorage("pulsebar.hasSeenWelcome") private var hasSeenWelcome = false
    @StateObject private var monitor = PulseMonitor()
    @State private var isFloating = false

    var body: some Scene {
        Window("PulseBar", id: "main") {
            Group {
                if hasSeenWelcome {
                    PulseHUDView(
                        monitor: monitor,
                        isWindowMode: true,
                        isFloating: $isFloating
                    )
                } else {
                    WelcomeView {
                        withAnimation(.easeOut(duration: 0.25)) {
                            hasSeenWelcome = true
                        }
                    }
                }
            }
            .background(WindowConfigurator(isFloating: isFloating))
            .onAppear {
                NSApp.activate(ignoringOtherApps: true)
            }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.center)

        MenuBarExtra {
            PulseHUDView(
                monitor: monitor,
                isWindowMode: false,
                onOpenMainWindow: {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "main")
                }
            )
        } label: {
            MenuBarStatusView(monitor: monitor)
        }
        .menuBarExtraStyle(.window)
    }
}

