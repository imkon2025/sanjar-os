import TartibData
import SwiftUI

/// One task, one timer. The minutes worked are added to the task.
struct FocusView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var taskId: String?
    @State private var minutes = 25
    @State private var started: Date?

    var body: some View {
        let tasks = Logic.dayPlan(model.data.tasks, now: Date()).filter { $0.status.isOpen }
        let task = tasks.first { $0.id == taskId } ?? tasks.first

        VStack(spacing: Theme.Space.xl) {
            Image("ArtFocus").resizable().scaledToFit().frame(height: 112).accessibilityHidden(true)
            if let task {
                if started == nil {
                    Picker(L.t("Задача", "Вазифа"), selection: Binding(get: { task.id }, set: { taskId = $0 })) {
                        ForEach(tasks) { Text($0.title).tag($0.id) }
                    }
                    Chips(options: [15, 25, 45, 60].map { ($0, L.t("\($0) мин", "\($0) дақ")) }, selection: $minutes)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(task.title).font(.title3.weight(.semibold)).multilineTextAlignment(.center)
                }
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let total = Double(minutes * 60)
                    let passed = started.map { context.date.timeIntervalSince($0) } ?? 0
                    let left = max(Int((total - passed).rounded()), 0)
                    ZStack {
                        ProgressRing(value: passed / total)
                        Text(String(format: "%02d:%02d", left / 60, left % 60))
                            .font(.system(size: 56, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                    }
                    .frame(width: 232, height: 232)
                }
                if started == nil {
                    Button(L.t("Начать", "Оғоз")) {
                        Haptic.tap()
                        started = Date()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else {
                    Button(L.t("Задача выполнена", "Вазифа иҷро шуд")) { finish(task, done: true) }
                        .buttonStyle(PrimaryButtonStyle())
                    Button(L.t("Остановить и записать время", "Қатъ карда, вақтро сабт кардан")) { finish(task, done: false) }
                }
            } else {
                TartibEmptyState(symbol: "checkmark.circle", title: L.t("На сегодня всё", "Барои имрӯз ҳамааш тайёр"),
                                 message: L.t("Добавьте задачу в план дня.", "Ба нақшаи рӯз вазифа илова кунед."))
            }
            Button(L.t("Закрыть", "Пӯшидан")) { dismiss() }.foregroundStyle(Theme.Palette.textSecondary)
        }
        .padding(Theme.Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Theme.Palette.textPrimary)
        .tartibSheet()
        // A call or the lock screen must not stop the timer: it counts from the start time.
        .interactiveDismissDisabled(started != nil)
    }

    private func finish(_ task: TaskItem, done: Bool) {
        var copy = task
        if let started { copy.actualMinutes += min(Int(Date().timeIntervalSince(started) / 60), minutes) }
        if done {
            copy.status = .completed
            copy.completedAt = Date()
            Haptic.success()
        }
        model.save(copy)
        dismiss()
    }
}
