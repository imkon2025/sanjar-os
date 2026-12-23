import Foundation
import TartibData
import UserNotifications

/// Local notifications only. The queue is rebuilt from the data after every change.
enum Notifications {
    static var enabled: Bool { UserDefaults.standard.bool(forKey: "notifications") }
    static var morningSummary: Bool { UserDefaults.standard.object(forKey: "morningSummary") as? Bool ?? true }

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

        // Counts only, no titles: this is readable on the lock screen.
        // A week ahead, rebuilt every time the app is opened.
        if morningSummary {
            for offset in 0..<7 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: Date()),
                      let time = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: day) else { continue }
                let s = Logic.summary(tasks: data.tasks, events: data.events, on: time)
                guard !s.isEmpty else { continue }
                var parts: [String] = []
                if s.tasks > 0 { parts.append(L.t("задач: \(s.tasks)", "вазифа: \(s.tasks)")) }
                if s.overdue > 0 { parts.append(L.t("из них просрочено: \(s.overdue)", "аз онҳо таъхирёфта: \(s.overdue)")) }
                if s.events > 0 {
                    let first = s.firstEvent.map { $0.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(L.locale)) } ?? ""
                    parts.append(L.t("событий: \(s.events), первое в \(first)", "чорабинӣ: \(s.events), аввалин соати \(first)"))
                }
                planned.append(("summary-\(offset)", time, L.t("Ваш день", "Рӯзи шумо"), parts.joined(separator: ", ")))
            }
        }

        let lastBackup = UserDefaults.standard.double(forKey: "lastBackup")
        if let since = lastBackup > 0 ? Date(timeIntervalSince1970: lastBackup) : data.firstRecord {
            // A week after the last copy, or tomorrow if that has already passed.
            let due = max(since.addingTimeInterval(7 * 86_400), calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date())
            planned.append(("backup", calendar.date(bySettingHour: 10, minute: 0, second: 0, of: due) ?? due,
                            L.t("Сделайте резервную копию", "Нусхаи эҳтиётӣ созед"),
                            L.t("Прошла неделя без копии", "Як ҳафта нусха сохта нашудааст")))
        }

        let habits = (data.habits ?? []).filter { $0.remindAt != nil }.prefix(10)
        for habit in habits {
            let content = UNMutableNotificationContent()
            content.title = habit.title
            content.body = L.t("Привычка на сегодня", "Одати имрӯз")
            content.sound = .default
            let time = calendar.dateComponents([.hour, .minute], from: habit.remindAt!)
            center.add(UNNotificationRequest(identifier: "habit-" + habit.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: time, repeats: true)))
        }

        // iOS keeps at most 64 pending notifications.
        for item in planned.filter({ $0.date > Date() }).sorted(by: { $0.date < $1.date }).prefix(64 - habits.count) {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
            center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }
}
