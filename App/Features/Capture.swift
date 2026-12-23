import SanjarData
import SwiftUI

struct CaptureView: View {
    @State private var task: TaskItem?
    @State private var idea: Idea?
    @State private var money: Money?
    @State private var event: Event?

    var body: some View {
        ScreenList(title: L.t("Добавить", "Илова кардан")) {
            row(L.t("Задачу", "Вазифа"), "checkmark.circle", "captureTask") { task = TaskItem() }
            row(L.t("Идею", "Идея"), "lightbulb", "captureIdea") { idea = Idea() }
            row(L.t("Расход", "Хароҷот"), "banknote", "captureExpense") { money = Money() }
            row(L.t("Заметку", "Ёддошт"), "note.text", "captureNote") {
                var note = Idea()
                note.category = .personal
                idea = note
            }
            row(L.t("Встречу", "Вохӯрӣ"), "calendar.badge.plus", "captureMeeting") { event = Event() }
            row(L.t("Голосовую запись", "Сабти овоз"), "mic", "captureVoice") {
                var note = Idea()
                note.title = L.t("Голосовая заметка ", "Ёддошти овозӣ ") + L.date(Date(), time: true)
                idea = note
            }
        }
        .sheet(item: $task) { TaskEditor(task: $0) }
        .sheet(item: $idea) { IdeaEditor(idea: $0) }
        .sheet(item: $money) { MoneyEditor(money: $0) }
        .sheet(item: $event) { EventEditor(event: $0) }
    }

    private func row(_ title: String, _ symbol: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).foregroundStyle(Theme.Palette.textPrimary).frame(minHeight: 32)
        }
        .accessibilityIdentifier(id)
    }
}
