import Foundation
import SanjarData
import UserNotifications

/// Local notifications only. The queue is rebuilt from the data after every change.
enum Notifications {
    static var enabled: Bool { UserDefaults.standard.bool(forKey: "notifications") }

    static func request() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func reschedule(_ data: Dataset) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard enabled else { return }

        var planned: [(id: String, date: Date, title: String, body: String)] = []
        let calendar = Calendar.current
        func morning(_ date: Date) -> Date { calendar.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date }

        for task in data.tasks where task.status.isOpen {
            if let date = task.remindAt { planned.append((task.id, date, task.title, L.t("Напоминание о задаче", "Ёдраскунии вазифа"))) }
            if let date = task.deadline {
                planned.append((task.id + "-due", morning(date), task.title, L.t("Срок задачи сегодня", "Мӯҳлати вазифа имрӯз аст")))
            }
        }
        for project in data.projects where project.status != .completed && project.status != .archived {
            if let date = project.deadline {
                planned.append((project.id, morning(date), project.name, L.t("Срок проекта сегодня", "Мӯҳлати лоиҳа имрӯз аст")))
            }
        }
        for event in data.events where event.remind {
            planned.append((event.id, event.start.addingTimeInterval(-900), event.title, L.t("Через 15 минут", "Пас аз 15 дақиқа")))
        }

        // iOS keeps at most 64 pending notifications.
        for item in planned.filter({ $0.date > Date() }).sorted(by: { $0.date < $1.date }).prefix(64) {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
            center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }
}
