import AppKit
import UserNotifications

enum Notifier {
    private static var center: UNUserNotificationCenter { .current() }

    static func requestPermission() {
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// İzin reddedildiyse macOS bildirimi sessizce yutar; panelde uyarmak için.
    static func isDenied() async -> Bool {
        await center.notificationSettings().authorizationStatus == .denied
    }

    static func openSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)")!)
    }

    static func slouchAlert() {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Dik otur")
        content.body = String(localized: "20 saniyedir kamburdasın. Başını kaldır, omuzları geri al.")
        content.sound = .default
        center.add(UNNotificationRequest(identifier: "slouch", content: content, trigger: nil))
    }
}

/// Menü penceresi açıkken de bildirim banner olarak görünsün.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
