import TartibData
import SwiftUI

struct ProjectEditor: View {
    let project: Project

    var body: some View {
        Editor(project, title: L.t("Проект", "Лоиҳа"), isValid: { filled($0.name) }) { $project in
            Section {
                TitleField(label: L.t("Название", "Ном"), text: $project.name)
                LongField(label: L.t("Описание", "Тавсиф"), text: $project.details)
                ClientPicker(selection: $project.clientId)
            }
            Section(L.t("Цвет и значок", "Ранг ва нишона")) {
                ProjectLook(color: $project.color, icon: $project.icon)
            }
            Section {
                EnumPicker(label: L.t("Статус", "Ҳолат"), selection: $project.status)
                EnumPicker(label: L.t("Приоритет", "Аввалият"), selection: $project.priority)
                OptionalDate(label: L.t("Начало", "Оғоз"), date: $project.startDate)
                OptionalDate(label: L.t("Срок", "Мӯҳлат"), date: $project.deadline)
                AmountField(label: L.t("Бюджет", "Буҷет"), amount: $project.budget)
                EnumPicker(label: L.t("Валюта", "Асъор"), selection: $project.currency)
            }
            Section { LongField(label: L.t("Заметки", "Ёддоштҳо"), text: $project.notes) }
        }
    }
}

extension Project {
    static let colors = ["315CEB", "7C4DEB", "1B9E8A", "E8833A", "D6456A", "5A6B8C"]
    static let icons = ["folder.fill", "megaphone.fill", "film.fill", "camera.fill", "cart.fill", "graduationcap.fill", "hammer.fill", "globe", "paintbrush.fill", "chart.line.uptrend.xyaxis"]

    var tint: Color { color.flatMap { UInt32($0, radix: 16) }.map(Color.init(hex:)) ?? Theme.Palette.accent }
    var symbol: String { icon ?? "folder.fill" }
}

private struct ProjectLook: View {
    @Binding var color: String?
    @Binding var icon: String?

    var body: some View {
        VStack(spacing: Theme.Space.m) {
            HStack {
                ForEach(Project.colors, id: \.self) { hex in
                    Button { color = hex } label: {
                        Circle().fill(Color(hex: UInt32(hex, radix: 16)!))
                            .frame(width: 32, height: 32)
                            .overlay { if (color ?? Project.colors[0]) == hex { Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(.white) } }
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .accessibilityLabel(L.t("Цвет", "Ранг") + " \(hex)")
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: Theme.Space.s) {
                ForEach(Project.icons, id: \.self) { name in
                    Button { icon = name } label: {
                        TartibIcon(symbol: name, color: (icon ?? "folder.fill") == name ? Theme.Palette.accent : Theme.Palette.textSecondary)
                    }
                    .accessibilityLabel(name)
                }
            }
        }
        .buttonStyle(.borderless)
    }
}

struct ProjectsView: View {
    private enum Filter: CaseIterable { case all, active, completed, archived }

    @EnvironmentObject private var model: AppModel
    @State private var showTasks = false
    @State private var query = ""
    @State private var filter = Filter.all
    @State private var openOnly = true
    @State private var project: Project?
    @State private var task: TaskItem?

    private var projects: [Project] {
        model.data.projects
            .filter { p in
                switch filter {
                case .all: p.status != .archived
                case .active: p.status == .active
                case .completed: p.status == .completed
                case .archived: p.status == .archived
                }
            }
            .filter { Logic.matches(query, [$0.name, $0.details, model.clientName($0.clientId) ?? ""]) }
            .sorted { ($0.deadline ?? .distantFuture) < ($1.deadline ?? .distantFuture) }
    }

    private var tasks: [TaskItem] {
        model.data.tasks
            .filter { !openOnly || $0.status.isOpen }
            .filter { Logic.matches(query, [$0.title, $0.details, $0.category]) }
            .sorted { ($0.deadline ?? .distantFuture, $1.priority.rank) < ($1.deadline ?? .distantFuture, $0.priority.rank) }
    }

    var body: some View {
        TartibScreen(title: L.t("Проекты", "Лоиҳаҳо")) {
            TartibSearchBar(query: $query)
            Picker("", selection: $showTasks) {
                Text(L.t("Проекты", "Лоиҳаҳо")).tag(false)
                Text(L.t("Задачи", "Вазифаҳо")).tag(true)
            }
            .pickerStyle(.segmented)

            if showTasks {
                Chips(options: [(true, L.t("Открытые", "Кушода")), (false, L.t("Все", "Ҳама"))], selection: $openOnly)
                if tasks.isEmpty {
                    TartibEmptyState(art: "ArtTasks", title: L.t("Задач нет", "Вазифа нест"),
                                     message: L.t("Сегодня пока нет задач. Отличный повод начать!", "Ҳоло вазифа нест. Вақти хуб барои оғоз!"))
                } else {
                    VStack(spacing: Theme.Space.m) {
                        ForEach(tasks) { item in TaskRow(task: item) { task = item } }
                    }
                    .tartibCard()
                }
            } else {
                Chips(options: [(Filter.all, L.t("Все", "Ҳама")), (.active, L.t("Активные", "Фаъол")),
                                (.completed, L.t("Завершённые", "Анҷомёфта")), (.archived, L.t("Архив", "Бойгонӣ"))], selection: $filter)
                if projects.isEmpty {
                    TartibEmptyState(art: "ArtProject", title: L.t("Проектов нет", "Лоиҳа нест"),
                                     message: L.t("Пока здесь тихо. Создадим первый проект?", "Ҳоло ин ҷо ором аст. Лоиҳаи аввалинро месозем?"),
                                     action: L.t("Новый проект", "Лоиҳаи нав")) { project = Project() }
                }
                ForEach(projects) { item in
                    NavigationLink(destination: ProjectDetail(id: item.id)) { card(item) }
                        .buttonStyle(PressStyle())
                }
            }
        }
        .toolbar {
            AddButton {
                if showTasks { task = TaskItem() } else { project = Project() }
            }
        }
        .sheet(item: $project) { ProjectEditor(project: $0) }
        .sheet(item: $task) { TaskEditor(task: $0) }
    }

    private func card(_ item: Project) -> some View {
        let progress = Logic.progress(of: item.id, in: model.data)
        let count = model.data.tasks.filter { $0.projectId == item.id }.count
        return VStack(alignment: .leading, spacing: Theme.Space.m) {
            HStack(spacing: Theme.Space.m) {
                TartibIcon(symbol: item.symbol, color: item.tint, size: 48)
                InfoRow(title: item.name,
                        subtitle: [model.clientName(item.clientId), item.status.label, item.deadline.map { L.date($0) }].compactMap { $0 }.joined(separator: ", "))
                Text("\(Int(progress * 100))%").font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(Theme.Palette.textPrimary)
            }
            TartibProgressBar(value: progress, color: item.tint)
            Text(L.t("Задач: \(count)", "Вазифаҳо: \(count)")).font(.footnote).foregroundStyle(Theme.Palette.textSecondary)
        }
        .tartibCard()
    }
}

struct ProjectDetail: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var editing: Project?
    @State private var task: TaskItem?
    @State private var stage: Stage?
    @State private var money: Money?

    var body: some View {
        if let project = model.data.projects.first(where: { $0.id == id }) {
            content(project)
        } else {
            // Deleted from its editor: leave the screen.
            Color.clear.onAppear { dismiss() }
        }
    }

    private static func history(_ project: Project, _ tasks: [TaskItem]) -> [(date: Date, text: String)] {
        var entries: [(date: Date, text: String)] = [(project.createdAt, L.t("Проект создан", "Лоиҳа сохта шуд"))]
        for task in tasks {
            entries.append((task.createdAt, L.t("Добавлена задача: ", "Вазифа илова шуд: ") + task.title))
            if let date = task.completedAt {
                entries.append((date, L.t("Выполнена задача: ", "Вазифа иҷро шуд: ") + task.title))
            }
        }
        return entries.sorted { $0.date > $1.date }
    }

    private func content(_ project: Project) -> some View {
        let stages = model.data.stages.filter { $0.projectId == id }.sorted { ($0.deadline ?? .distantFuture, $0.createdAt) < ($1.deadline ?? .distantFuture, $1.createdAt) }
        let tasks = model.data.tasks.filter { $0.projectId == id }
        let records = model.data.money.filter { $0.projectId == id }.sorted { $0.date > $1.date }
        let totals = Logic.totals(records)
        let progress = Logic.progress(of: id, in: model.data)
        let history = Self.history(project, tasks)

        return ScreenList(title: project.name) {
            Section(L.t("Обзор", "Шарҳ")) {
                InfoRow(title: L.t("Прогресс", "Пешрафт"), value: "\(Int(progress * 100))%")
                ProgressView(value: progress)
                InfoRow(title: L.t("Статус", "Ҳолат"), value: project.status.label)
                InfoRow(title: L.t("Приоритет", "Аввалият"), value: project.priority.label)
                if let client = model.clientName(project.clientId) { InfoRow(title: L.t("Клиент", "Муштарӣ"), value: client) }
                if let date = project.startDate { InfoRow(title: L.t("Начало", "Оғоз"), value: L.date(date)) }
                if let date = project.deadline { InfoRow(title: L.t("Срок", "Мӯҳлат"), value: L.date(date)) }
                if project.budget > 0 { InfoRow(title: L.t("Бюджет", "Буҷет"), value: L.money(project.budget, project.currency)) }
                if !project.details.isEmpty { Text(project.details) }
                if !project.notes.isEmpty { Text(project.notes).foregroundStyle(Theme.Palette.textSecondary) }
            }

            Section(L.t("Этапы", "Марҳилаҳо")) {
                ForEach(stages) { item in
                    HStack(spacing: Theme.Space.m) {
                        Button {
                            var copy = item
                            copy.done.toggle()
                            model.save(copy)
                        } label: {
                            Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(item.done ? Theme.Palette.success : Theme.Palette.textSecondary)
                        }
                        .accessibilityIdentifier("stage-\(item.title)")
                        Button { stage = item } label: { InfoRow(title: item.title, value: item.deadline.map { L.date($0) } ?? "") }
                    }
                    .buttonStyle(.borderless)
                }
                Button(L.t("Добавить этап", "Илова кардани марҳила")) {
                    var new = Stage()
                    new.projectId = id
                    stage = new
                }
                .accessibilityIdentifier("addStage")
            }

            Section(L.t("Задачи", "Вазифаҳо")) {
                ForEach(tasks) { item in TaskRow(task: item) { task = item } }
                Button(L.t("Добавить задачу", "Илова кардани вазифа")) {
                    var new = TaskItem()
                    new.projectId = id
                    new.clientId = project.clientId
                    task = new
                }
            }

            Section(L.t("Финансы", "Молия")) {
                ForEach(Currency.allCases.filter { totals[$0] != nil }, id: \.self) { currency in
                    InfoRow(title: L.t("Прибыль", "Фоида"), value: L.money(totals[currency]!.profit, currency))
                }
                ForEach(records) { item in
                    Button { money = item } label: { MoneyRow(money: item) }
                }
                Button(L.t("Добавить запись", "Илова кардани сабт")) {
                    var new = Money()
                    new.projectId = id
                    new.clientId = project.clientId
                    new.currency = project.currency
                    money = new
                }
            }

            AttachmentsSection(ownerId: id)

            Section(L.t("История", "Таърих")) {
                ForEach(Array(history.prefix(15).enumerated()), id: \.offset) { _, entry in
                    InfoRow(title: entry.text, subtitle: L.date(entry.date, time: true))
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button(L.t("Изменить", "Таҳрир")) { editing = project }.accessibilityIdentifier("edit")
        }
        .sheet(item: $editing) { ProjectEditor(project: $0) }
        .sheet(item: $task) { TaskEditor(task: $0) }
        .sheet(item: $money) { MoneyEditor(money: $0) }
        .sheet(item: $stage) { item in
            Editor(item, title: L.t("Этап", "Марҳила"), isValid: { filled($0.title) }) { $stage in
                TitleField(label: L.t("Название", "Ном"), text: $stage.title)
                OptionalDate(label: L.t("Срок", "Мӯҳлат"), date: $stage.deadline)
                Toggle(L.t("Готово", "Омода"), isOn: $stage.done)
            }
        }
    }
}
