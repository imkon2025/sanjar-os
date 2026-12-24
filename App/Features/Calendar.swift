import TartibData
import SwiftUI

struct EventEditor: View {
    let event: Event

    var body: some View {
        Editor(event, title: L.t("Событие", "Чорабинӣ"), isValid: { filled($0.title) }, prepare: { event in
            if event.end < event.start { event.end = event.start.addingTimeInterval(3600) }
        }) { $event in
            Section {
                TitleField(label: L.t("Название", "Ном"), text: $event.title)
                EnumPicker(label: L.t("Тип", "Намуд"), selection: $event.kind)
                DatePicker(L.t("Начало", "Оғоз"), selection: $event.start)
                DatePicker(L.t("Конец", "Анҷом"), selection: $event.end, in: event.start...)
                Toggle(L.t("Напомнить за 15 минут", "15 дақиқа пеш ёдрас кардан"), isOn: $event.remind)
                TextField(L.t("Место", "Ҷой"), text: $event.location)
                LongField(label: L.t("Заметки", "Ёддоштҳо"), text: $event.notes)
            }
            Section {
                ProjectPicker(selection: $event.projectId)
                ClientPicker(selection: $event.clientId)
            }
        }
    }
}

private struct DayEntry: Identifiable {
    enum Source { case event(Event), task(TaskItem), project(Project), content(TartibData.Content) }
    let id: String
    let date: Date
    let title: String
    let kind: String
    let source: Source
}

struct CalendarView: View {
    private enum Mode: CaseIterable { case month, week, agenda }

    @EnvironmentObject private var model: AppModel
    @State private var mode = Mode.month
    @State private var month = Date()
    @State private var selected = Date()
    @State private var event: Event?
    @State private var task: TaskItem?
    @State private var project: Project?
    @State private var content: TartibData.Content?

    private let calendar = Calendar.tartib

    private var entries: [DayEntry] {
        let data = model.data
        var result = data.events.map { DayEntry(id: $0.id, date: $0.start, title: $0.title, kind: $0.kind.label, source: .event($0)) }
        result += data.tasks.compactMap { t in
            guard t.status.isOpen, let date = t.deadline else { return nil }
            return DayEntry(id: t.id, date: date, title: t.title, kind: L.t("Срок задачи", "Мӯҳлати вазифа"), source: .task(t))
        }
        result += data.projects.compactMap { p in
            guard p.status != .archived, let date = p.deadline else { return nil }
            return DayEntry(id: p.id, date: date, title: p.name, kind: L.t("Срок проекта", "Мӯҳлати лоиҳа"), source: .project(p))
        }
        result += data.contents.compactMap { c in
            guard let date = c.publishDate else { return nil }
            return DayEntry(id: c.id, date: date, title: c.title, kind: L.t("Публикация", "Нашр"), source: .content(c))
        }
        return result.sorted { $0.date < $1.date }
    }

    var body: some View {
        let entries = entries
        let conflicts = Logic.conflicts(model.data.events)
        let busy = Set(entries.map { calendar.startOfDay(for: $0.date) })

        TartibScreen(title: L.t("Календарь", "Тақвим")) {
            Picker("", selection: $mode) {
                Text(L.t("Месяц", "Моҳ")).tag(Mode.month)
                Text(L.t("Неделя", "Ҳафта")).tag(Mode.week)
                Text(L.t("Повестка", "Рӯйхат")).tag(Mode.agenda)
            }
            .pickerStyle(.segmented)

            switch mode {
            case .month:
                MonthGrid(month: $month, selected: $selected, busy: busy)
                day(selected, entries, conflicts)
            case .week:
                week(busy)
                day(selected, entries, conflicts)
            case .agenda:
                let start = calendar.startOfDay(for: Date())
                let end = calendar.date(byAdding: .day, value: 30, to: start)!
                let upcoming = Dictionary(grouping: entries.filter { $0.date >= start && $0.date < end }) { calendar.startOfDay(for: $0.date) }
                if upcoming.isEmpty { TartibEmptyState(art: "ArtCalendar", title: L.t("На 30 дней ничего нет", "Дар 30 рӯз чизе нест")) }
                ForEach(upcoming.keys.sorted(), id: \.self) { date in
                    day(date, entries, conflicts)
                }
            }
        }
        .toolbar {
            AddButton {
                var new = Event()
                let time = calendar.dateComponents([.hour], from: Date())
                new.start = calendar.date(bySettingHour: min((time.hour ?? 9) + 1, 23), minute: 0, second: 0, of: selected) ?? selected
                new.end = new.start.addingTimeInterval(3600)
                event = new
            }
        }
        .sheet(item: $event) { EventEditor(event: $0) }
        .sheet(item: $task) { TaskEditor(task: $0) }
        .sheet(item: $project) { ProjectEditor(project: $0) }
        .sheet(item: $content) { ContentEditor(content: $0) }
    }

    private func week(_ busy: Set<Date>) -> some View {
        let start = calendar.dateInterval(of: .weekOfYear, for: selected)!.start
        func move(_ weeks: Int) { selected = calendar.date(byAdding: .day, value: weeks * 7, to: selected)! }
        return VStack(spacing: Theme.Space.s) {
            HStack {
                Button { move(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 32) }
                    .buttonStyle(PressStyle())
                Spacer()
                Text(selected.formatted(.dateTime.month(.wide).year().locale(L.locale))).font(.headline)
                Spacer()
                Button { move(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 32) }
                    .buttonStyle(PressStyle())
            }
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { offset in
                    let date = calendar.date(byAdding: .day, value: offset, to: start)!
                    VStack(spacing: Theme.Space.xs) {
                        Text(date.formatted(.dateTime.weekday(.abbreviated).locale(L.locale))).font(.caption).foregroundStyle(Theme.Palette.textSecondary)
                        DayCell(date: date, selected: $selected, busy: busy)
                    }
                }
            }
        }
        .buttonStyle(.borderless)
        .tartibCard(padding: Theme.Space.m)
    }

    private func day(_ date: Date, _ entries: [DayEntry], _ conflicts: Set<String>) -> some View {
        let items = entries.filter { calendar.isDate($0.date, inSameDayAs: date) }
        return VStack(alignment: .leading, spacing: Theme.Space.m) {
            TartibHeader(title: date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(L.locale)))
            if items.isEmpty { EmptyRow(text: L.t("Свободный день", "Рӯзи холӣ")) }
            ForEach(items) { row($0, conflicts) }
        }
        .tartibCard()
    }

    private func row(_ entry: DayEntry, _ conflicts: Set<String>) -> some View {
        Button {
            switch entry.source {
            case .event(let item): event = item
            case .task(let item): task = item
            case .project(let item): project = item
            case .content(let item): content = item
            }
        } label: {
            HStack(spacing: Theme.Space.m) {
                Text(entry.date.formatted(.dateTime.hour().minute().locale(L.locale)))
                    .font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.Palette.accentText)
                    .frame(minWidth: 48, alignment: .leading)
                InfoRow(title: entry.title, subtitle: entry.kind,
                        value: conflicts.contains(entry.id) ? L.t("Пересечение", "Бархӯрд") : "",
                        valueColor: Theme.Palette.warningText)
            }
        }
        .buttonStyle(PressStyle())
    }
}
