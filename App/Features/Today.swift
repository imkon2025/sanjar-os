import TartibData
import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var model: AppModel
    @State private var task: TaskItem?
    @State private var event: Event?
    @State private var money: Money?
    @State private var idea: Idea?
    @State private var focusing = false
    @State private var news = ""
    @AppStorage("lastBackup") private var lastBackup = 0.0
    @AppStorage("closedNews") private var closedNews = ""
    @AppStorage("language") private var language = "tg"
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let now = Date()
        let profile = model.data.profile ?? Profile()
        let plan = Logic.dayPlan(model.data.tasks, now: now)
        let done = plan.filter { $0.status == .completed }.count
        let overdue = plan.filter { Logic.isOverdue($0, now: now) }.count
        let upcoming = model.data.events.filter { $0.end >= now }.sorted { $0.start < $1.start }.prefix(3)
        let balance = Logic.totals(model.data.money)
        let currency = balance[.TJS] != nil ? .TJS : (Currency.allCases.first { balance[$0] != nil } ?? .TJS)
        let active = model.data.projects.filter { $0.status == .active }
        let week = Calendar.current.date(byAdding: .day, value: -7, to: now)!
        let weekDone = model.data.tasks.filter { ($0.completedAt ?? .distantPast) >= week }.count

        TartibScreen(title: L.t("Сегодня", "Имрӯз")) {
            hero(profile, now: now, done: done, total: plan.count)

            HStack(spacing: Theme.Space.m) {
                stat("checkmark.circle.fill", "\(done)/\(plan.count)", L.t("Задачи сегодня", "Вазифаҳои имрӯз"))
                stat("banknote.fill", Amount.text(balance[currency]?.profit ?? 0), L.t("Баланс, \(currency.rawValue)", "Бақия, \(currency.rawValue)"), Theme.Palette.success)
            }

            if Logic.backupDue(last: lastBackup > 0 ? Date(timeIntervalSince1970: lastBackup) : nil, firstRecord: model.data.firstRecord, now: now) {
                NavigationLink(destination: BackupView()) {
                    HStack(spacing: Theme.Space.m) {
                        TartibIcon(symbol: "externaldrive.badge.exclamationmark", color: Theme.Palette.warning)
                        InfoRow(title: L.t("Сделайте резервную копию", "Нусхаи эҳтиётӣ созед"),
                                subtitle: L.t("Прошла неделя без копии. Без неё данные не вернуть.", "Як ҳафта нусха сохта нашуд. Бе он маълумотро барқарор карда намешавад."))
                    }
                    .tartibCard()
                }
                .buttonStyle(PressStyle())
            }

            if !news.isEmpty && news != closedNews {
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    TartibHeader(title: L.t("Новости", "Навигарӣ"), action: L.t("Закрыть", "Пӯшидан")) { closedNews = news }
                    Text(news)
                }
                .tartibCard()
            }

            actions

            GameCard()

            VStack(alignment: .leading, spacing: Theme.Space.m) {
                TartibHeader(title: L.t("План на сегодня", "Нақшаи имрӯз"))
                if overdue > 0 {
                    Text(L.t("Просрочено: \(overdue)", "Таъхирёфта: \(overdue)"))
                        .font(.subheadline.weight(.medium)).foregroundStyle(Theme.Palette.dangerText)
                }
                if plan.isEmpty {
                    TartibEmptyState(art: "ArtTasks", title: L.t("Сегодня пока нет задач", "Ҳоло барои имрӯз вазифа нест"),
                                     message: L.t("Отличный повод начать!", "Вақти хуб барои оғоз!"))
                }
                ForEach(plan) { item in TaskRow(task: item) { task = item } }
                Button {
                    var new = TaskItem()
                    new.plannedDay = Date()
                    new.status = .planned
                    task = new
                } label: {
                    Label(L.t("Новая задача на сегодня", "Вазифаи нав барои имрӯз"), systemImage: "plus")
                        .frame(minHeight: 32)
                }
                .accessibilityIdentifier("addTask")
            }
            .tartibCard()

            if !active.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    TartibHeader(title: L.t("Активные проекты", "Лоиҳаҳои фаъол"))
                    ForEach(active.prefix(3)) { project in
                        let progress = Logic.progress(of: project.id, in: model.data)
                        NavigationLink(destination: ProjectDetail(id: project.id)) {
                            VStack(spacing: Theme.Space.s) {
                                InfoRow(title: project.name, value: "\(Int(progress * 100))%")
                                TartibProgressBar(value: progress)
                            }
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .tartibCard()
            }

            if !upcoming.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    TartibHeader(title: L.t("Ближайшие события", "Чорабиниҳои наздик"))
                    ForEach(Array(upcoming)) { item in
                        Button { event = item } label: {
                            HStack(spacing: Theme.Space.m) {
                                TartibIcon(symbol: "clock.fill", size: 36)
                                InfoRow(title: item.title, subtitle: L.date(item.start, time: true))
                            }
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .tartibCard()
            }

            Button { focusing = true } label: {
                HStack {
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text(L.t("Режим фокуса", "Тамаркуз")).font(.headline)
                        Text(L.t("Одна задача и таймер", "Як вазифа ва вақтсанҷ")).font(.subheadline)
                    }
                    Spacer()
                    Image("ArtFocus").resizable().scaledToFit().frame(height: 72).accessibilityHidden(true)
                }
                .foregroundStyle(Theme.Palette.textPrimary)
                .tartibCard()
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("focus")

            HStack(spacing: Theme.Space.m) {
                stat("chart.bar.fill", "\(weekDone)", L.t("Выполнено за 7 дней", "Дар 7 рӯз иҷро шуд"))
                stat("folder.fill", "\(active.count)", L.t("Проекты в работе", "Лоиҳаҳои фаъол"))
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        // Without a navigation bar the text would scroll under the clock.
        .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 0).background(.ultraThinMaterial) }
        // Again on every return to the app and on a language change.
        .task(id: "\(language) \(scenePhase == .active)") {
            guard scenePhase == .active else { return }
            Notifications.reschedule(model.data)
            news = await News.fetch(language: language)
        }
        .sheet(item: $task) { TaskEditor(task: $0) }
        .sheet(item: $event) { EventEditor(event: $0) }
        .sheet(item: $money) { MoneyEditor(money: $0) }
        .sheet(item: $idea) { IdeaEditor(idea: $0) }
        .sheet(isPresented: $focusing) { FocusView() }
    }

    private func greeting(_ now: Date) -> String {
        switch Calendar.current.component(.hour, from: now) {
        case 5..<12: L.t("Доброе утро", "Субҳ ба хайр")
        case 12..<18: L.t("Добрый день", "Рӯз ба хайр")
        case 18..<23: L.t("Добрый вечер", "Шом ба хайр")
        default: L.t("Доброй ночи", "Шаб ба хайр")
        }
    }

    private func hero(_ profile: Profile, now: Date, done: Int, total: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text(L.appName).font(.title3.weight(.bold))
                    Text(L.slogan).font(.caption).foregroundStyle(Theme.Palette.textSecondary)
                }
                .padding(.leading, 52)
                .overlay(alignment: .leading) { Image("Logo").resizable().frame(width: 44, height: 44).accessibilityHidden(true) }
                Spacer()
                NavigationLink(destination: ProfileView()) { Avatar(photo: profile.photo, size: 44) }
                    .accessibilityLabel(L.t("Профиль", "Профил"))
            }
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text(greeting(now) + (profile.name.isEmpty ? "" : ",\n" + (profile.name.split(separator: " ").first.map(String.init) ?? "")))
                        .font(.title.weight(.semibold))
                    Text(now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(L.locale)))
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
                Spacer(minLength: 0)
                Image("ArtRibbon").resizable().scaledToFit().frame(width: 128, height: 128).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Text(total == 0 ? L.t("План пуст", "Нақша холист") : L.t("\(done) из \(total) \(total % 10 == 1 && total % 100 != 11 ? "задачи" : "задач")", "\(done) аз \(total) вазифа"))
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                    .accessibilityIdentifier("dayProgress")
                if total > 0 { DayRuler(done: done, total: total) }
            }
        }
        .foregroundStyle(Theme.Palette.textPrimary)
        .padding(.top, Theme.Space.s)
    }

    private func stat(_ symbol: String, _ value: String, _ label: String, _ color: Color = Theme.Palette.accent) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            TartibIcon(symbol: symbol, color: color, size: 36)
            Text(value).font(.title2.weight(.bold)).monospacedDigit().foregroundStyle(Theme.Palette.textPrimary).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.footnote).foregroundStyle(Theme.Palette.textSecondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .tartibCard()
    }

    private var actions: some View {
        HStack(spacing: Theme.Space.m) {
            action(L.t("Задача", "Вазифа"), "checkmark") {
                var new = TaskItem()
                new.plannedDay = Date()
                new.status = .planned
                task = new
            }
            action(L.t("Расход", "Хароҷот"), "arrow.up") { money = Money() }
            action(L.t("Идея", "Идея"), "lightbulb") { idea = Idea() }
            action(L.t("Встреча", "Вохӯрӣ"), "calendar") { event = Event() }
        }
    }

    private func action(_ title: String, _ symbol: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(spacing: Theme.Space.s) {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(Theme.hero, in: Circle())
                Text(title).font(.caption).foregroundStyle(Theme.Palette.textSecondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("quick-\(symbol)")
    }
}
