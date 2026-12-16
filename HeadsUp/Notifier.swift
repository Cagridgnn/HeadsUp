import Foundation
import UserNotifications

enum Notifier {
    private static var center: UNUserNotificationCenter { .current() }

    static func requestPermission() {
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func slouchAlert() {
        let content = UNMutableNotificationContent()
        content.title = "Dik otur"
        content.body = "Yarım dakikadır kamburdasın. Başını kaldır, omuzları geri al."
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
