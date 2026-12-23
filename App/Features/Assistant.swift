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

/// The assistant is not offered yet. The rules above stay for when it returns.
struct AssistantView: View {
    var body: some View {
        VStack(spacing: Theme.Space.l) {
            Image(systemName: "wrench.and.screwdriver")
                .font(.system(size: 56))
                .foregroundStyle(Theme.Palette.accentText)
                .accessibilityHidden(true)
            Text(L.t("AI-помощник в разработке", "Ёрдамчии AI дар коркард аст"))
                .font(.largeTitle.weight(.medium))
                .foregroundStyle(Theme.Palette.textPrimary)
        }
        .multilineTextAlignment(.center)
        .padding(Theme.Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Palette.background)
    }
}
