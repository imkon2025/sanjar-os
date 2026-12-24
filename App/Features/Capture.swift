import TartibData
import SwiftUI

/// The quick add menu behind the middle button of the tab bar.
struct CaptureView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var task: TaskItem?
    @State private var project: Project?
    @State private var client: Client?
    @State private var money: Money?
    @State private var idea: Idea?
    @State private var event: Event?
    @State private var content: TartibData.Content?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                Text(L.t("Что добавить?", "Чиро илова кунем?")).font(.title2.weight(.semibold))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Theme.Space.m), count: 2), spacing: Theme.Space.m) {
                    tile(L.t("Задача", "Вазифа"), "checkmark.circle.fill", "captureTask") { task = TaskItem() }
                    tile(L.t("Проект", "Лоиҳа"), "folder.fill", "captureProject") { project = Project() }
                    tile(L.t("Клиент", "Муштарӣ"), "person.2.fill", "captureClient") { client = Client() }
                    tile(L.t("Доход", "Даромад"), "arrow.down.circle.fill", "captureIncome", Theme.Palette.success) {
                        var new = Money()
                        new.kind = .income
                        new.category = .client
                        money = new
                    }
                    tile(L.t("Расход", "Хароҷот"), "arrow.up.circle.fill", "captureExpense", Theme.Palette.danger) { money = Money() }
                    tile(L.t("Идея", "Идея"), "lightbulb.fill", "captureIdea", Theme.Palette.warning) { idea = Idea() }
                    tile(L.t("Событие", "Чорабинӣ"), "calendar.badge.plus", "captureMeeting") { event = Event() }
                    tile(L.t("Контент", "Контент"), "film.fill", "captureContent") { content = TartibData.Content() }
                    tile(L.t("Заметка", "Ёддошт"), "note.text", "captureNote") {
                        var note = Idea()
                        note.category = .personal
                        idea = note
                    }
                    tile(L.t("Голос", "Овоз"), "mic.fill", "captureVoice") {
                        var note = Idea()
                        note.title = L.t("Голосовая заметка ", "Ёддошти овозӣ ") + L.date(Date(), time: true)
                        idea = note
                    }
                }
                Button(L.t("Закрыть", "Пӯшидан")) { dismiss() }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("closeCapture")
                    .buttonStyle(LinkStyle())
            }
            .padding(Theme.Space.xl)
        }
        .presentationDetents([.large])
        .tartibSheet()
        .sheet(item: $task) { TaskEditor(task: $0) }
        .sheet(item: $project) { ProjectEditor(project: $0) }
        .sheet(item: $client) { ClientEditor(client: $0) }
        .sheet(item: $money) { MoneyEditor(money: $0) }
        .sheet(item: $idea) { IdeaEditor(idea: $0) }
        .sheet(item: $event) { EventEditor(event: $0) }
        .sheet(item: $content) { ContentEditor(content: $0) }
    }

    private func tile(_ title: String, _ symbol: String, _ id: String, _ color: Color = Theme.Palette.accent, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                TartibIcon(symbol: symbol, color: color)
                Text(title).font(.body.weight(.medium)).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
            }
            .tartibCard()
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
    }
}
