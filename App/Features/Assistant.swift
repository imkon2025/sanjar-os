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
        if has("reels", "рилс", "сторис", "идея для", "идея барои") {
            let ideas = data.ideas.filter { $0.category == .content && $0.status != .archived }
            let contents = data.contents.filter { $0.status == .idea }
            let hits = ideas.map(SearchHit.idea) + contents.map(SearchHit.content)
            return Reply(text: hits.isEmpty
                ? L.t("Идей для контента пока нет. Запишите первую через «+».", "Ҳоло идеяи контент нест. Аввалинашро тавассути «+» нависед.")
                : L.t("Ваши идеи для контента: \(hits.count). Начните с «\(hits[0].title)».", "Идеяҳои контенти шумо: \(hits.count). Аз «\(hits[0].title)» оғоз кунед."),
                         hits: hits)
        }
        if has("привыч", "одат") {
            let habits = data.habits ?? []
            let done = habits.filter { $0.isDone(on: now) }.count
            return Reply(text: L.t("Привычки сегодня: \(done) из \(habits.count).", "Одатҳои имрӯз: \(done) аз \(habits.count)."))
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
        TartibScreen(title: L.t("Ассистент", "Ёрдамчӣ")) {
            if messages.isEmpty {
                VStack(spacing: Theme.Space.m) {
                    Sticker(name: "ArtAssistant", height: 160)
                    Text(L.t("Чем помочь?", "Чӣ гуна кӯмак карда метавонам?"))
                        .font(.title2.weight(.semibold)).multilineTextAlignment(.center)
                    Text(ai.unavailableReason == nil
                         ? L.t("Локальная модель готова. Данные не покидают iPhone.", "Модели маҳаллӣ омода аст. Маълумот аз iPhone берун намеравад.")
                         : L.t("Отвечаю по вашим данным на этом iPhone: готовые команды и поиск. Свободный разговор пока в разработке.",
                               "Аз рӯйи маълумоти шумо дар ҳамин iPhone ҷавоб медиҳам: фармонҳои тайёр ва ҷустуҷӯ. Суҳбати озод ҳоло дар коркард аст."))
                        .font(.footnote).foregroundStyle(Theme.Palette.textSecondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                quick(L.t("План дня на сегодня", "Нақшаи рӯз барои имрӯз"), "sun.max.fill")
                quick(L.t("Что просрочено?", "Чӣ таъхир ёфт?"), "exclamationmark.circle.fill")
                quick(L.t("Расходы за месяц", "Хароҷоти ин моҳ"), "chart.pie.fill")
                quick(L.t("Как идут проекты?", "Лоиҳаҳо чӣ хеланд?"), "folder.fill")
                quick(L.t("Идея для Reels", "Идея барои Reels"), "film.fill")
                quick(L.t("Отчёт за неделю", "Ҳисоботи ҳафта"), "doc.text.fill")
            } else {
                Button(L.t("Новый разговор", "Суҳбати нав")) { messages = [] }.font(.subheadline)
                    .buttonStyle(LinkStyle())
            }

            ForEach(messages.reversed()) { message in
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    Text(message.question).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.Palette.accentText)
                    Text(message.reply.text).textSelection(.enabled)
                    if let task = message.reply.proposal {
                        Button(L.t("Создать задачу", "Сохтани вазифа")) {
                            model.save(task)
                            Haptic.success()
                            if let i = messages.firstIndex(where: { $0.id == message.id }) {
                                messages[i].reply = Reply(text: L.t("Задача создана.", "Вазифа сохта шуд."))
                            }
                        }
                        .accessibilityIdentifier("confirmProposal")
                    }
                    HitRows(hits: message.reply.hits)
                }
                .tartibCard()
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: Theme.Space.s) {
                TartibTextField(prompt: L.t("Спросите или «добавь задачу …»", "Пурсед ё «вазифа илова кун …»"), text: $input, id: "question")
                    .onSubmit { ask(input) }
                Button { ask(input) } label: { Image(systemName: "arrow.up.circle.fill").font(.system(size: 40)) }
                    .disabled(!filled(input) || thinking)
                    .accessibilityLabel(L.t("Отправить", "Фиристодан"))
                    .accessibilityIdentifier("send")
                    .buttonStyle(PressStyle())
            }
            .padding(Theme.Space.m)
            .background(.ultraThinMaterial)
        }
    }

    private func quick(_ text: String, _ symbol: String) -> some View {
        Button { ask(text) } label: {
            HStack(spacing: Theme.Space.m) {
                TartibIcon(symbol: symbol, size: 36)
                Text(text).font(.body.weight(.medium)).foregroundStyle(Theme.Palette.textPrimary)
                Spacer()
            }
            .tartibCard(padding: Theme.Space.m)
        }
        .buttonStyle(PressStyle())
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
