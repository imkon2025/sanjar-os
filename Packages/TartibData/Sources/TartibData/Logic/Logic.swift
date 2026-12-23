import Foundation

public enum Amount {
    /// "1 250,50" -> 125050. Returns nil for anything that is not a non-negative amount with at most 2 decimals.
    public static func parse(_ text: String) -> Int? {
        let clean = text.replacingOccurrences(of: ",", with: ".").filter { !$0.isWhitespace }
        let parts = clean.split(separator: ".", omittingEmptySubsequences: false)
        guard !clean.isEmpty, parts.count <= 2 else { return nil }
        guard parts.allSatisfy({ $0.allSatisfy { "0123456789".contains($0) } }) else { return nil }
        let fraction = parts.count == 2 ? String(parts[1]) : ""
        guard fraction.count <= 2, let whole = Int(parts[0].isEmpty ? "0" : String(parts[0])), whole <= 1_000_000_000_000 else { return nil }
        return whole * 100 + (Int(fraction.padding(toLength: 2, withPad: "0", startingAt: 0)) ?? 0)
    }

    public static func text(_ minor: Int) -> String {
        let sign = minor < 0 ? "-" : ""
        let value = abs(minor)
        return value % 100 == 0 ? "\(sign)\(value / 100)" : String(format: "%@%d.%02d", sign, value / 100, value % 100)
    }
}

public struct Totals: Equatable, Sendable {
    public var income = 0, expense = 0, owedToMe = 0, iOwe = 0
    public init() {}
    public var profit: Int { income - expense }
}

public enum Logic {
    /// Totals per currency. Amounts in different currencies are never added together.
    public static func totals(_ money: [Money], in interval: DateInterval? = nil) -> [Currency: Totals] {
        var result: [Currency: Totals] = [:]
        for m in money where m.deletedAt == nil {
            // Open debts are a balance, so the period does not apply to them.
            if m.kind.isDebt {
                if m.settled { continue }
                if m.kind == .debtToMe { result[m.currency, default: Totals()].owedToMe += m.amount }
                else { result[m.currency, default: Totals()].iOwe += m.amount }
                continue
            }
            if let interval, !(m.date >= interval.start && m.date < interval.end) { continue }
            if m.kind.isIncoming { result[m.currency, default: Totals()].income += m.amount }
            else { result[m.currency, default: Totals()].expense += m.amount }
        }
        return result
    }

    public static func isOverdue(_ task: TaskItem, now: Date, calendar: Calendar = .current) -> Bool {
        guard task.status.isOpen, let deadline = task.deadline else { return false }
        return deadline < calendar.startOfDay(for: now)
    }

    /// Tasks that belong to the given day: overdue, due, planned, or finished that day.
    /// Open tasks come first, ordered by priority and then deadline.
    public static func dayPlan(_ tasks: [TaskItem], now: Date, calendar: Calendar = .current) -> [TaskItem] {
        func today(_ date: Date?) -> Bool { date.map { calendar.isDate($0, inSameDayAs: now) } ?? false }
        return tasks.filter { t in
            guard t.deletedAt == nil, t.status != .cancelled else { return false }
            if t.status == .completed { return today(t.completedAt) }
            if let planned = t.plannedDay, planned < calendar.startOfDay(for: now) || today(planned) { return true }
            return today(t.deadline) || isOverdue(t, now: now, calendar: calendar)
        }.sorted { a, b in
            if a.status.isOpen != b.status.isOpen { return a.status.isOpen }
            if a.priority != b.priority { return a.priority.rank > b.priority.rank }
            return (a.deadline ?? .distantFuture) < (b.deadline ?? .distantFuture)
        }
    }

    /// True when a week has passed since the last backup, or since the first record if there is none yet.
    public static func backupDue(last: Date?, firstRecord: Date?, now: Date) -> Bool {
        guard let since = last ?? firstRecord else { return false }
        return now.timeIntervalSince(since) >= 7 * 86_400
    }

    public struct DaySummary: Equatable, Sendable {
        /// Open tasks of the day, the overdue ones included.
        public var tasks = 0, overdue = 0, events = 0
        public var firstEvent: Date?
        public var isEmpty: Bool { tasks == 0 && events == 0 }
    }

    public static func summary(tasks: [TaskItem], events: [Event], on day: Date, calendar: Calendar = .current) -> DaySummary {
        let plan = dayPlan(tasks, now: day, calendar: calendar).filter { $0.status.isOpen }
        let today = events.filter { $0.deletedAt == nil && calendar.isDate($0.start, inSameDayAs: day) }
        return DaySummary(tasks: plan.count, overdue: plan.filter { isOverdue($0, now: day, calendar: calendar) }.count,
                          events: today.count, firstEvent: today.map(\.start).min())
    }

    /// Share of done work: tasks and stages together.
    public static func progress(of projectId: String, in data: Dataset) -> Double {
        let tasks = data.tasks.filter { $0.projectId == projectId && $0.deletedAt == nil && $0.status != .cancelled }
        let stages = data.stages.filter { $0.projectId == projectId && $0.deletedAt == nil }
        let total = tasks.count + stages.count
        guard total > 0 else { return 0 }
        let done = tasks.filter { $0.status == .completed }.count + stages.filter(\.done).count
        return Double(done) / Double(total)
    }

    /// Ids of events that overlap another event.
    public static func conflicts(_ events: [Event]) -> Set<String> {
        let sorted = events.filter { $0.deletedAt == nil }.sorted { $0.start < $1.start }
        var result = Set<String>()
        var latest: Event?
        for event in sorted {
            if let previous = latest, event.start < previous.end {
                result.insert(previous.id)
                result.insert(event.id)
            }
            if latest == nil || event.end > latest!.end { latest = event }
        }
        return result
    }

    /// Case insensitive match that also works for Cyrillic (SQLite LIKE does not).
    public static func matches(_ query: String, _ fields: [String]) -> Bool {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        let text = fields.joined(separator: " ")
        return words.allSatisfy { text.localizedCaseInsensitiveContains($0) }
    }
}

public enum CSV {
    static let header = "id,date,kind,amount,currency,category,note,settled"

    public static func export(_ money: [Money]) -> String {
        let format = ISO8601DateFormatter()
        let rows = money.filter { $0.deletedAt == nil }.sorted { $0.date < $1.date }.map { m in
            [m.id, format.string(from: m.date), m.kind.rawValue, Amount.text(m.amount), m.currency.rawValue,
             m.category.rawValue, m.note, m.settled ? "1" : "0"].map(quote).joined(separator: ",")
        }
        return ([header] + rows).joined(separator: "\r\n") + "\r\n"
    }

    static func quote(_ value: String) -> String {
        // A leading =, +, - or @ would be run as a formula by spreadsheet apps.
        let safe = value.first.map { "=+-@".contains($0) } == true ? "'" + value : value
        guard safe.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return safe }
        return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    public static func rows(_ text: String) -> [[String]] {
        var rows: [[String]] = [], row: [String] = [], field = ""
        var quoted = false
        var index = text.unicodeScalars.startIndex
        let scalars = text.unicodeScalars
        while index < scalars.endIndex {
            let c = Character(scalars[index])
            let next = scalars.index(after: index)
            if quoted {
                if c == "\"" {
                    if next < scalars.endIndex, scalars[next] == "\"" { field.append("\""); index = scalars.index(after: next); continue }
                    quoted = false
                } else { field.unicodeScalars.append(scalars[index]) }
            } else if c == "\"" { quoted = true }
            else if c == "," { row.append(field); field = "" }
            else if c == "\n" { row.append(field); rows.append(row); row = []; field = "" }
            else if c != "\r" { field.unicodeScalars.append(scalars[index]) }
            index = next
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        return rows
    }

    public struct Import: Sendable {
        public var added: [Money] = []
        public var duplicates = 0, invalid = 0
    }

    /// Reads a file with a header row. Columns date, kind and amount are required.
    /// Rows already present (by id, or by date, kind, amount, currency and note) are skipped.
    public static func parse(_ text: String, existing: [Money]) -> Import {
        var result = Import()
        let all = rows(text.replacingOccurrences(of: "\u{FEFF}", with: ""))
        guard let head = all.first?.map({ $0.lowercased() }) else { return result }
        let full = ISO8601DateFormatter()
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US_POSIX")
        day.dateFormat = "yyyy-MM-dd"

        func fingerprint(_ m: Money) -> String {
            "\(day.string(from: m.date))|\(m.kind.rawValue)|\(m.amount)|\(m.currency.rawValue)|\(m.note)"
        }
        var ids = Set(existing.map(\.id))
        var prints = Set(existing.map(fingerprint))

        for row in all.dropFirst() where !(row.count == 1 && row[0].isEmpty) {
            func value(_ name: String) -> String {
                guard let i = head.firstIndex(of: name), i < row.count else { return "" }
                return row[i]
            }
            guard let date = full.date(from: value("date")) ?? day.date(from: value("date")),
                  let kind = MoneyKind(rawValue: value("kind")),
                  let amount = Amount.parse(value("amount")) else { result.invalid += 1; continue }
            var m = Money()
            if !value("id").isEmpty { m.id = value("id") }
            m.date = date
            m.kind = kind
            m.amount = amount
            if !value("currency").isEmpty {
                guard let currency = Currency(rawValue: value("currency").uppercased()) else { result.invalid += 1; continue }
                m.currency = currency
            }
            m.category = MoneyCategory(rawValue: value("category")) ?? .other
            m.note = value("note")
            m.settled = value("settled") == "1"
            if ids.contains(m.id) || prints.contains(fingerprint(m)) { result.duplicates += 1; continue }
            ids.insert(m.id)
            prints.insert(fingerprint(m))
            result.added.append(m)
        }
        return result
    }
}
