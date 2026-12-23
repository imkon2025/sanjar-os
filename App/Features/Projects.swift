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

struct ProjectsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showTasks = false
    @State private var query = ""
    @State private var projectStatus: ProjectStatus?
    @State private var openOnly = true
    @State private var project: Project?
    @State private var task: TaskItem?

    private var projects: [Project] {
        model.data.projects
            .filter { projectStatus == nil ? $0.status != .archived : $0.status == projectStatus }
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
        ScreenList(title: L.t("Проекты", "Лоиҳаҳо")) {
            Picker("", selection: $showTasks) {
                Text(L.t("Проекты", "Лоиҳаҳо")).tag(false)
                Text(L.t("Задачи", "Вазифаҳо")).tag(true)
            }
            .pickerStyle(.segmented)

            if showTasks {
                Toggle(L.t("Только открытые", "Танҳо кушода"), isOn: $openOnly)
                if tasks.isEmpty { EmptyRow(text: L.t("Задач нет", "Вазифа нест")) }
                ForEach(tasks) { item in TaskRow(task: item) { task = item } }
            } else {
                Picker(L.t("Статус", "Ҳолат"), selection: $projectStatus) {
                    Text(L.t("Все, кроме архива", "Ҳама, ғайр аз бойгонӣ")).tag(ProjectStatus?.none)
                    ForEach(ProjectStatus.allCases, id: \.self) { Text($0.label).tag(ProjectStatus?.some($0)) }
                }
                if projects.isEmpty { EmptyRow(text: L.t("Проектов нет", "Лоиҳа нест")) }
                ForEach(projects) { item in
                    NavigationLink(destination: ProjectDetail(id: item.id)) {
                        VStack(spacing: Theme.Space.s) {
                            InfoRow(title: item.name,
                                    subtitle: [model.clientName(item.clientId), item.status.label, item.deadline.map { L.date($0) }].compactMap { $0 }.joined(separator: ", "),
                                    value: "\(Int(Logic.progress(of: item.id, in: model.data) * 100))%")
                            ProgressView(value: Logic.progress(of: item.id, in: model.data))
                        }
                    }
                }
            }
        }
        .searchable(text: $query, prompt: L.t("Поиск", "Ҷустуҷӯ"))
        .toolbar {
            AddButton {
                if showTasks { task = TaskItem() } else { project = Project() }
            }
        }
        .sheet(item: $project) { ProjectEditor(project: $0) }
        .sheet(item: $task) { TaskEditor(task: $0) }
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
