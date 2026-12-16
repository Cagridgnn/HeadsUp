import AppKit
import SwiftUI
import UserNotifications

@main
struct HeadsUpApp: App {
    @State private var monitor: PostureMonitor
    private let tracker: HeadTracker
    private let notificationDelegate = NotificationDelegate()

    init() {
        let monitor = PostureMonitor()
        monitor.onAlert = Notifier.slouchAlert
        _monitor = State(initialValue: monitor)
        tracker = HeadTracker(monitor: monitor)
        UNUserNotificationCenter.current().delegate = notificationDelegate
        Notifier.requestPermission()
    }

    var body: some Scene {
        MenuBarExtra {
            PostureView(monitor: monitor)
        } label: {
            Image(nsImage: Self.icon(for: monitor))
        }
        .menuBarExtraStyle(.window)

        Window("İstatistikler", id: "stats") {
            StatsView(monitor: monitor)
        }
        .windowResizability(.contentSize)
    }

    /// Menü çubuğu ikonları normalde tek renk (template); renk için template'i kapatıyoruz.
    static func icon(for monitor: PostureMonitor) -> NSImage {
        let color: NSColor? = switch (monitor.pitch, monitor.baseline) {
        case (nil, _), (_, nil): nil                        // AirPods yok ya da kalibre edilmedi
        default: monitor.isSlouching ? .systemOrange : .systemGreen
        }
        let name = monitor.pitch == nil ? "airpods" : "figure.stand"
        let base = NSImage(systemSymbolName: name, accessibilityDescription: "HeadsUp")!
        guard let color else { base.isTemplate = true; return base }
        let image = base.withSymbolConfiguration(.init(paletteColors: [color]))!
        image.isTemplate = false
        return image
    }
}
