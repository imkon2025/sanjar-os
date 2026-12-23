import TartibData
import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var model: AppModel
    @State private var task: TaskItem?
    @State private var event: Event?
    @State private var news = ""
    @AppStorage("lastBackup") private var lastBackup = 0.0
    @AppStorage("closedNews") private var closedNews = ""
    @AppStorage("language") private var language = "tg"
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let now = Date()
        let name = model.data.profile?.name ?? ""
        let plan = Logic.dayPlan(model.data.tasks, now: now)
        let done = plan.filter { $0.status == .completed }.count
        let overdue = plan.filter { Logic.isOverdue($0, now: now) }.count
        let upcoming = model.data.events.filter { $0.end >= now }.sorted { $0.start < $1.start }.prefix(3)
        let today = Logic.totals(model.data.money, in: Calendar.current.dateInterval(of: .day, for: now))
        let active = model.data.projects.filter { $0.status == .active }.count

        ScreenList(title: L.t("Сегодня", "Имрӯз")) {
            if Logic.backupDue(last: lastBackup > 0 ? Date(timeIntervalSince1970: lastBackup) : nil, firstRecord: model.data.firstRecord, now: now) {
                Section {
                    NavigationLink(destination: BackupView()) {
                        InfoRow(title: L.t("Сделайте резервную копию", "Нусхаи эҳтиётӣ созед"),
                                subtitle: L.t("Прошла неделя без копии. Без неё данные не вернуть.", "Як ҳафта нусха сохта нашуд. Бе он маълумотро барқарор карда намешавад."))
                    }
                }
            }

            if !news.isEmpty && news != closedNews {
                Section(L.t("Новости", "Навигарӣ")) {
                    Text(news)
                    Button(L.t("Закрыть", "Пӯшидан")) { closedNews = news }
                }
            }

            Section {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    Text(([name, now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(L.locale))].filter { !$0.isEmpty }).joined(separator: ", "))
                        .foregroundStyle(Theme.Palette.textSecondary)
                    Text(plan.isEmpty ? L.t("План пуст", "Нақша холист") : L.t("\(done) из \(plan.count) \(plan.count % 10 == 1 && plan.count % 100 != 11 ? "задачи" : "задач")", "\(done) аз \(plan.count) вазифа"))
                        .font(.largeTitle.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .accessibilityIdentifier("dayProgress")
                    if !plan.isEmpty { DayRuler(done: done, total: plan.count) }
                }
                .padding(.vertical, Theme.Space.s)
                if overdue > 0 {
                    InfoRow(title: L.t("Просрочено", "Таъхирёфта"), value: "\(overdue)", valueColor: Theme.Palette.danger)
                }
                InfoRow(title: L.t("Активные проекты", "Лоиҳаҳои фаъол"), value: "\(active)")
                ForEach(Currency.allCases.filter { (today[$0]?.income ?? 0) + (today[$0]?.expense ?? 0) > 0 }, id: \.self) { currency in
                    InfoRow(title: L.t("Сегодня: доход и расход", "Имрӯз: даромад ва хароҷот"),
                            value: "+\(Amount.text(today[currency]!.income)) / −\(Amount.text(today[currency]!.expense)) \(currency.rawValue)")
                }
            }

            Section(L.t("План дня", "Нақшаи рӯз")) {
                if plan.isEmpty { EmptyRow(text: L.t("Добавьте задачу на сегодня", "Барои имрӯз вазифа илова кунед")) }
                ForEach(plan) { item in TaskRow(task: item) { task = item } }
                Button(L.t("Новая задача на сегодня", "Вазифаи нав барои имрӯз")) {
                    var new = TaskItem()
                    new.plannedDay = Date()
                    new.status = .planned
                    task = new
                }
                .accessibilityIdentifier("addTask")
            }

            if !upcoming.isEmpty {
                Section(L.t("Ближайшие события", "Чорабиниҳои наздик")) {
                    ForEach(Array(upcoming)) { item in
                        Button { event = item } label: { InfoRow(title: item.title, subtitle: L.date(item.start, time: true)) }
                    }
                }
            }

            Section(L.t("Разделы", "Бахшҳо")) {
                link(L.t("Профиль", "Профил"), "person.crop.circle") { ProfileView() }
                link(L.t("Клиенты", "Муштариён"), "person.2") { ClientsView() }
                link(L.t("Контент", "Контент"), "film") { ContentStudioView() }
                link(L.t("Идеи", "Идеяҳо"), "lightbulb") { IdeasView() }
                link(L.t("Финансы", "Молия"), "banknote") { FinanceView() }
                link(L.t("Поиск", "Ҷустуҷӯ"), "magnifyingglass") { SearchView() }
                link(L.t("Настройки", "Танзимот"), "gearshape") { SettingsView() }
            }
        }
        // Again on every return to the app and on a language change.
        .task(id: "\(language) \(scenePhase == .active)") {
            guard scenePhase == .active else { return }
            Notifications.reschedule(model.data)
            news = await News.fetch(language: language)
        }
        .sheet(item: $task) { TaskEditor(task: $0) }
        .sheet(item: $event) { EventEditor(event: $0) }
    }

    private func link<Destination: View>(_ title: String, _ symbol: String, @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink(destination: destination()) {
            Label(title, systemImage: symbol).foregroundStyle(Theme.Palette.textPrimary)
        }
    }
}
