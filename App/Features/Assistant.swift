import TartibData
import SwiftUI

struct Reply {
    var text: String
    var hits: [SearchHit] = []
    /// A task the user asked to create. Saved only after confirmation.
    var proposal: TaskItem?
}

/// Answers from the stored data with fixed rules, so it works on every iPhone.
enum Assistant {
    static func rules(_ question: String, data: Dataset, now: Date = Date()) -> Reply? {
        let q = question.lowercased()
        func has(_ words: String...) -> Bool { words.contains { q.contains($0) } }

        for prefix in ["добавь задачу", "создай задачу", "вазифа илова кун", "вазифа соз", "задача:", "вазифа:"] where q.hasPrefix(prefix) {
            let title = question.dropFirst(prefix.count).trimmingCharacters(in: CharacterSet(charactersIn: " :"))
            guard filled(title) else { return Reply(text: L.t("Напишите название задачи после команды.", "Пас аз фармон номи вазифаро нависед.")) }
            var task = TaskItem()
            task.title = title
            task.plannedDay = now
            task.status = .planned
            return Reply(text: L.t("Создать задачу на сегодня: «\(title)»?", "Барои имрӯз вазифа сохта шавад: «\(title)»?"), proposal: task)
        }
        if has("просроч", "таъхир", "ақиб", "қафо") {
            let late = data.tasks.filter { Logic.isOverdue($0, now: now) }
            let projects = data.projects.filter { p in p.status == .active && (p.deadline.map { $0 < Calendar.current.startOfDay(for: now) } ?? false) }
            return Reply(text: L.t("Просрочено задач: \(late.count), проектов: \(projects.count).", "Вазифаҳои таъхирёфта: \(late.count), лоиҳаҳо: \(projects.count)."),
                         hits: late.map(SearchHit.task) + projects.map(SearchHit.project))
        }
        if has("сегодня", "имрӯз", "план дня", "нақшаи рӯз") {
            let plan = Logic.dayPlan(data.tasks, now: now).filter { $0.status.isOpen }
            let events = data.events.filter { Calendar.current.isDate($0.start, inSameDayAs: now) }
            let first = plan.first.map { L.t("\nНачните с «\($0.title)».", "\nАз «\($0.title)» оғоз кунед.") } ?? ""
            return Reply(text: L.t("Открытых задач на сегодня: \(plan.count), событий: \(events.count).", "Вазифаҳои кушодаи имрӯз: \(plan.count), чорабиниҳо: \(events.count).") + first,
                         hits: events.map(SearchHit.event) + plan.map(SearchHit.task))
        }
        if has("расход", "доход", "финанс", "прибыл", "хароҷот", "даромад", "молия", "фоида") {
            let month = Calendar.current.dateInterval(of: .month, for: now)!
            let totals = Logic.totals(data.money, in: month)
            guard !totals.isEmpty else { return Reply(text: L.t("За этот месяц записей нет.", "Дар ин моҳ сабт нест.")) }
            var lines = Currency.allCases.compactMap { c in totals[c].map { t in
                L.t("\(c.rawValue): доход \(Amount.text(t.income)), расход \(Amount.text(t.expense)), прибыль \(Amount.text(t.profit))",
                    "\(c.rawValue): даромад \(Amount.text(t.income)), хароҷот \(Amount.text(t.expense)), фоида \(Amount.text(t.profit))")
            } }
            let spent = data.money.filter { $0.kind.isOutgoing && $0.date >= month.start && $0.date < month.end }
            let groups = Dictionary(grouping: spent) { "\($0.category.label) (\($0.currency.rawValue))" }.mapValues { $0.reduce(0) { $0 + $1.amount } }
            lines += groups.sorted { $0.value > $1.value }.prefix(3).map { "\($0.key): \(Amount.text($0.value))" }
            return Reply(text: lines.joined(separator: "\n"))
        }
        if has("отчёт", "отчет", "недел", "ҳафта", "ҳисобот") {
            let start = Calendar.current.date(byAdding: .day, value: -7, to: now)!
            let done = data.tasks.filter { ($0.completedAt ?? .distantPast) >= start }
            let ideas = data.ideas.filter { $0.createdAt >= start }.count
            let published = data.contents.filter { $0.status == .published && ($0.publishDate ?? .distantPast) >= start }.count
            return Reply(text: L.t("За 7 дней: задач выполнено \(done.count), новых идей \(ideas), публикаций \(published).",
                                  "Дар 7 рӯз: вазифаҳои иҷрошуда \(done.count), идеяҳои нав \(ideas), нашрҳо \(published)."),
                         hits: done.map(SearchHit.task))
        }
        if has("проект", "лоиҳа") {
            let active = data.projects.filter { $0.status == .active }
            let lines = active.map { "\($0.name): \(Int(Logic.progress(of: $0.id, in: data) * 100))%" }
            return Reply(text: active.isEmpty ? L.t("Активных проектов нет.", "Лоиҳаи фаъол нест.") : lines.joined(separator: "\n"),
                         hits: active.map(SearchHit.project))
        }
        return nil
    }

    /// The records related to the question, never the whole database.
    static func context(for hits: [SearchHit]) -> String {
        hits.prefix(12).map { "\($0.kind): \($0.title)" }.joined(separator: "\n")
    }

    static func keywords(_ question: String) -> [String] {
        question.split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count > 3 }
    }
}

private struct Message: Identifiable {
    let id = UUID()
    let question: String
    var reply: Reply
}

struct AssistantView: View {
    @EnvironmentObject private var model: AppModel
    @State private var input = ""
    @State private var messages: [Message] = []
    @State private var thinking = false

    var body: some View {
        let ai = LocalAI.current()
        ScreenList(title: L.t("Ассистент", "Ёрдамчӣ")) {
            Section {
                if ai.unavailableReason != nil {
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        Label(L.t("AI-помощник в разработке", "Ёрдамчии AI дар коркард аст"), systemImage: "wrench.and.screwdriver")
                            .font(.headline)
                        Text(L.t("Свободные вопросы пока не работают. Готовые команды ниже и поиск работают.",
                                 "Саволҳои озод ҳоло кор намекунанд. Фармонҳои тайёри поён ва ҷустуҷӯ кор мекунанд."))
                            .font(.subheadline)
                            .foregroundStyle(Theme.Palette.textSecondary)
                    }
                } else {
                    EmptyRow(text: L.t("Локальная модель готова. Данные не покидают iPhone.", "Модели маҳаллӣ омода аст. Маълумот аз iPhone берун намеравад."))
                }
                quick(L.t("Что сегодня?", "Имрӯз чӣ кор дорам?"))
                quick(L.t("Что просрочено?", "Чӣ таъхир ёфт?"))
                quick(L.t("Расходы за месяц", "Хароҷоти ин моҳ"))
                quick(L.t("Как идут проекты?", "Лоиҳаҳо чӣ хеланд?"))
                quick(L.t("Отчёт за неделю", "Ҳисоботи ҳафта"))
            }

            ForEach(messages.reversed()) { message in
                Section(message.question) {
                    Text(message.reply.text).textSelection(.enabled)
                    if let task = message.reply.proposal {
                        Button(L.t("Создать задачу", "Сохтани вазифа")) {
                            model.save(task)
                            if let i = messages.firstIndex(where: { $0.id == message.id }) {
                                messages[i].reply = Reply(text: L.t("Задача создана.", "Вазифа сохта шуд."))
                            }
                        }
                        .accessibilityIdentifier("confirmProposal")
                    }
                    HitRows(hits: message.reply.hits)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: Theme.Space.s) {
                TextField(L.t("Спросите или «добавь задачу …»", "Пурсед ё «вазифа илова кун …»"), text: $input)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { ask(input) }
                    .accessibilityIdentifier("question")
                Button { ask(input) } label: { Image(systemName: "arrow.up.circle.fill").font(.title) }
                    .disabled(!filled(input) || thinking)
                    .accessibilityIdentifier("send")
            }
            .padding(Theme.Space.m)
            .background(Theme.Palette.surface)
        }
    }

    private func quick(_ text: String) -> some View {
        Button(text) { ask(text) }
    }

    private func ask(_ question: String) {
        guard filled(question), !thinking else { return }
        input = ""
        if let reply = Assistant.rules(question, data: model.data) {
            messages.append(Message(question: question, reply: reply))
            return
        }
        // No rule matched: look the words up, then let the local model phrase an answer if there is one.
        var hits: [SearchHit] = []
        var seen = Set<String>()
        for word in Assistant.keywords(question) {
            for hit in SearchHit.find(String(word.prefix(max(4, word.count - 2))), in: model.data) where seen.insert(hit.id).inserted {
                hits.append(hit)
            }
        }
        var found = hits.isEmpty ? L.t("Ничего не найдено.", "Чизе ёфт нашуд.") : L.t("Вот что нашлось:", "Ин ёфт шуд:")
        if LocalAI.current().unavailableReason != nil {
            found = L.t("Свободные ответы пока в разработке. ", "Ҷавобҳои озод ҳоло дар коркарданд. ") + found
        }
        messages.append(Message(question: question, reply: Reply(text: found, hits: hits)))

        let ai = LocalAI.current()
        guard ai.unavailableReason == nil else { return }
        let id = messages[messages.count - 1].id
        thinking = true
        Task {
            defer { thinking = false }
            do {
                let text = try await ai.answer(question, context: Assistant.context(for: hits))
                if let i = messages.firstIndex(where: { $0.id == id }) { messages[i].reply.text = text }
            } catch {
                model.errorMessage = L.t("Модель не смогла ответить.", "Модел ҷавоб дода натавонист.")
            }
        }
    }
}
