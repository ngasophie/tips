import Foundation
import UserNotifications

/// One repeating daily reminder to close out the shift.
@MainActor
final class Notifier {
    private let center = UNUserNotificationCenter.current()
    private static let id = "counted.daily"

    func status() async -> UNAuthorizationStatus { await center.notificationSettings().authorizationStatus }

    func requestAuthorization() async -> Bool {
        switch await status() {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        default: return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        }
    }

    /// Minutes after midnight, or nil to turn the reminder off.
    func schedule(minutes: Int?) async {
        center.removePendingNotificationRequests(withIdentifiers: [Self.id])
        guard let minutes else { return }
        let content = UNMutableNotificationContent()
        content.title = "Close out your shift"
        content.body = "Log tonight's tips while you still remember them."
        content.sound = .default
        var parts = DateComponents()
        parts.hour = minutes / 60
        parts.minute = minutes % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: Self.id, content: content, trigger: trigger))
    }
}
