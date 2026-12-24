import TartibData
import SwiftUI

struct TaskEditor: View {
    let task: TaskItem

    var body: some View {
        Editor(task, title: L.t("Задача", "Вазифа"), isValid: { filled($0.title) }, prepare: { task in
            if task.status != .completed { task.completedAt = nil }
            else if task.completedAt == nil { task.completedAt = Date() }
        }) { $task in
            Section {
                TitleField(label: L.t("Название", "Ном"), text: $task.title)
                LongField(label: L.t("Описание", "Тавсиф"), text: $task.details)
            }
            Section {
                EnumPicker(label: L.t("Приоритет", "Аввалият"), selection: $task.priority)
                EnumPicker(label: L.t("Статус", "Ҳолат"), selection: $task.status)
                OptionalDate(label: L.t("Срок", "Мӯҳлат"), date: $task.deadline)
                OptionalDate(label: L.t("День в плане", "Рӯзи нақша"), date: $task.plannedDay)
                OptionalDate(label: L.t("Напомнить", "Ёдраскунӣ"), date: $task.remindAt, components: [.date, .hourAndMinute])
            }
            Section {
                ProjectPicker(selection: $task.projectId)
                ClientPicker(selection: $task.clientId)
                TextField(L.t("Категория", "Категория"), text: $task.category)
                CountField(label: L.t("Оценка, минут", "Вақти пешбинӣ, дақиқа"), value: $task.estimatedMinutes)
                CountField(label: L.t("Факт, минут", "Вақти воқеӣ, дақиқа"), value: $task.actualMinutes)
            }
        }
    }
}

struct TaskRow: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem
    let edit: () -> Void

    private var subtitle: String {
        [model.projectName(task.projectId), task.deadline.map { L.date($0) }, task.priority == .medium ? nil : task.priority.label]
            .compactMap { $0 }.joined(separator: ", ")
    }

    var body: some View {
        HStack(spacing: Theme.Space.m) {
            Button {
                let completing = task.status != .completed
                model.toggleDone(task)
                if completing {
                    Haptic.success()
                    let left = Logic.dayPlan(model.data.tasks, now: Date()).contains { $0.status.isOpen }
                    Winter.shared.celebrate(dayFinished: !left)
                }
            } label: {
                Image(systemName: task.status == .completed ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.status == .completed ? Theme.Palette.accent : Theme.Palette.softBlue)
                    .symbolEffect(.bounce, value: task.status == .completed)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(L.t("Выполнено", "Иҷро шуд"))
            .accessibilityIdentifier("done-\(task.title)")
            Button(action: edit) {
                InfoRow(title: task.title, subtitle: subtitle,
                        value: Logic.isOverdue(task, now: Date()) ? L.t("Просрочена", "Таъхир") : "",
                        valueColor: Theme.Palette.dangerText)
            }
        }
        .buttonStyle(.borderless)
        .contextMenu {
            Button(L.t("В план дня", "Ба нақшаи рӯз"), systemImage: "sun.max") {
                var copy = task
                copy.plannedDay = Date()
                if copy.status == .inbox { copy.status = .planned }
                model.save(copy)
            }
            Button(L.t("Удалить", "Нест кардан"), systemImage: "trash", role: .destructive) { model.trash(task) }
        }
        .swipeActions {
            Button(L.t("Удалить", "Нест кардан"), role: .destructive) { model.trash(task) }
        }
        .swipeActions(edge: .leading) {
            Button(L.t("В план дня", "Ба нақшаи рӯз")) {
                var copy = task
                copy.plannedDay = Date()
                if copy.status == .inbox { copy.status = .planned }
                model.save(copy)
            }
            .tint(Theme.Palette.accentFill)
        }
    }
}
