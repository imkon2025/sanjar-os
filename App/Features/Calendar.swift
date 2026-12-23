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
    @EnvironmentObject private var model: AppModel
    @State private var agenda = false
    @State private var month = Date()
    @State private var selected = Date()
    @State private var event: Event?
    @State private var task: TaskItem?
    @State private var project: Project?
    @State private var content: TartibData.Content?

    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        return calendar
    }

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

        ScreenList(title: L.t("Календарь", "Тақвим")) {
            Picker("", selection: $agenda) {
                Text(L.t("Месяц", "Моҳ")).tag(false)
                Text(L.t("Повестка", "Рӯйхат")).tag(true)
            }
            .pickerStyle(.segmented)

            if agenda {
                let start = calendar.startOfDay(for: Date())
                let end = calendar.date(byAdding: .day, value: 30, to: start)!
                let upcoming = Dictionary(grouping: entries.filter { $0.date >= start && $0.date < end }) { calendar.startOfDay(for: $0.date) }
                if upcoming.isEmpty { EmptyRow(text: L.t("На 30 дней ничего нет", "Дар 30 рӯз чизе нест")) }
                ForEach(upcoming.keys.sorted(), id: \.self) { day in
                    Section(day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(L.locale))) {
                        ForEach(upcoming[day]!) { row($0, conflicts) }
                    }
                }
            } else {
                Section { grid(entries) }
                Section(selected.formatted(.dateTime.day().month(.wide).locale(L.locale))) {
                    let day = entries.filter { calendar.isDate($0.date, inSameDayAs: selected) }
                    if day.isEmpty { EmptyRow(text: L.t("Свободный день", "Рӯзи холӣ")) }
                    ForEach(day) { row($0, conflicts) }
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

    private func row(_ entry: DayEntry, _ conflicts: Set<String>) -> some View {
        Button {
            switch entry.source {
            case .event(let item): event = item
            case .task(let item): task = item
            case .project(let item): project = item
            case .content(let item): content = item
            }
        } label: {
            InfoRow(title: entry.title,
                    subtitle: "\(entry.date.formatted(.dateTime.hour().minute().locale(L.locale))), \(entry.kind)",
                    value: conflicts.contains(entry.id) ? L.t("Пересечение", "Бархӯрд") : "",
                    valueColor: Theme.Palette.warning)
        }
    }

    private func grid(_ entries: [DayEntry]) -> some View {
        let start = calendar.dateInterval(of: .month, for: month)!.start
        let count = calendar.range(of: .day, in: .month, for: month)!.count
        let offset = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let busy = Set(entries.map { calendar.startOfDay(for: $0.date) })
        let weekdays = L.t("Пн Вт Ср Чт Пт Сб Вс", "Дш Сш Чш Пш Ҷм Шн Яш").split(separator: " ").map(String.init)

        return VStack(spacing: Theme.Space.s) {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 32) }
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year().locale(L.locale))).font(.headline)
                Spacer()
                Button { shift(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 32) }
            }
            let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { Text($0).font(.caption).foregroundStyle(Theme.Palette.textSecondary).frame(maxWidth: .infinity) }
            }
            // One list with one id per cell: blanks before the first day, then the days.
            LazyVGrid(columns: columns, spacing: Theme.Space.xs) {
                ForEach(0..<(offset + count), id: \.self) { cell in
                    if cell < offset {
                        Color.clear.frame(height: 40)
                    } else {
                        dayCell(calendar.date(byAdding: .day, value: cell - offset, to: start)!, busy: busy)
                    }
                }
            }
        }
        .buttonStyle(.borderless)
    }

    private func dayCell(_ date: Date, busy: Set<Date>) -> some View {
        Button { selected = date } label: {
            VStack(spacing: 2) {
                Text("\(calendar.component(.day, from: date))")
                    .monospacedDigit()
                    .foregroundStyle(calendar.isDateInToday(date) ? Theme.Palette.accentText : Theme.Palette.textPrimary)
                Circle().fill(busy.contains(date) ? Theme.Palette.accent : .clear).frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(calendar.isDate(date, inSameDayAs: selected) ? Theme.Palette.hairline : .clear,
                        in: RoundedRectangle(cornerRadius: Theme.Radius.control))
        }
    }

    private func shift(_ months: Int) {
        month = calendar.date(byAdding: .month, value: months, to: month)!
        selected = calendar.dateInterval(of: .month, for: month)!.start
    }
}
