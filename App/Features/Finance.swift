import Charts
import TartibData
import SwiftUI
import UniformTypeIdentifiers

struct MoneyEditor: View {
    let money: Money

    var body: some View {
        Editor(money, title: L.t("Операция", "Амалиёт"), isValid: { $0.amount > 0 }) { $money in
            Section {
                EnumPicker(label: L.t("Тип", "Намуд"), selection: $money.kind)
                AmountField(label: L.t("Сумма", "Маблағ"), amount: $money.amount)
                EnumPicker(label: L.t("Валюта", "Асъор"), selection: $money.currency)
                EnumPicker(label: L.t("Категория", "Категория"), selection: $money.category)
                DatePicker(L.t("Дата", "Сана"), selection: $money.date, displayedComponents: .date)
                TitleField(label: L.t("Комментарий", "Эзоҳ"), text: $money.note)
                if money.kind.isDebt { Toggle(L.t("Долг закрыт", "Қарз баста шуд"), isOn: $money.settled) }
            }
            Section {
                ProjectPicker(selection: $money.projectId)
                ClientPicker(selection: $money.clientId)
            }
            AttachmentsSection(ownerId: money.id)
        }
    }
}

struct MoneyRow: View {
    let money: Money

    var body: some View {
        let sign = money.kind.isIncoming ? "+" : money.kind.isOutgoing ? "−" : ""
        InfoRow(title: money.note.isEmpty ? money.category.label : money.note,
                subtitle: "\(money.kind.label), \(L.date(money.date))\(money.settled && money.kind.isDebt ? L.t(", закрыт", ", баста") : "")",
                value: sign + L.money(money.amount, money.currency),
                valueColor: money.kind.isIncoming ? Theme.Palette.successText : Theme.Palette.textPrimary)
    }
}

struct CSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    var text: String
    init(text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        // The byte order mark lets Excel read Cyrillic.
        FileWrapper(regularFileWithContents: Data(("\u{FEFF}" + text).utf8))
    }
}

struct FinanceView: View {
    private enum Period: CaseIterable { case month, year, range }

    @EnvironmentObject private var model: AppModel
    @State private var period = Period.month
    @State private var month = Date()
    @State private var from = Calendar.current.date(byAdding: .month, value: -1, to: Date())!
    @State private var to = Date()
    @State private var currency = Currency.TJS
    @State private var query = ""
    @State private var editing: Money?
    @State private var exporting = false
    @State private var importing = false
    @State private var pending: CSV.Import?
    /// Somoni for one dollar, typed by the user. Nothing is fetched.
    @AppStorage("usdRate") private var rate = ""

    private var interval: DateInterval {
        let calendar = Calendar.current
        switch period {
        case .month: return calendar.dateInterval(of: .month, for: month)!
        case .year: return calendar.dateInterval(of: .year, for: month)!
        case .range:
            let start = calendar.startOfDay(for: min(from, to))
            return DateInterval(start: start, end: calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: max(from, to)))!)
        }
    }

    /// TJS and USD are always offered; other currencies only when there are records in them.
    private var currencies: [Currency] {
        Currency.allCases.filter { c in c == .TJS || c == .USD || model.data.money.contains { $0.currency == c } }
    }

    var body: some View {
        let all = model.data.money
        let interval = interval
        let totals = Logic.totals(all, in: interval)[currency] ?? Totals()
        let records = all
            .filter { $0.currency == currency && !$0.kind.isDebt && $0.date >= interval.start && $0.date < interval.end }
            .filter { Logic.matches(query, [$0.note, $0.category.label, $0.kind.label, model.clientName($0.clientId) ?? "", model.projectName($0.projectId) ?? ""]) }
            .sorted { $0.date > $1.date }
        let debts = all.filter { $0.currency == currency && $0.kind.isDebt && !$0.settled }.sorted { $0.date < $1.date }
        let advances = records.filter { $0.kind == .advance }.reduce(0) { $0 + $1.amount }

        TartibScreen(title: L.t("Финансы", "Молия")) {
            Picker(L.t("Период", "Давра"), selection: $period) {
                Text(L.t("Месяц", "Моҳ")).tag(Period.month)
                Text(L.t("Год", "Сол")).tag(Period.year)
                Text(L.t("Даты", "Санаҳо")).tag(Period.range)
            }
            .pickerStyle(.segmented)
            Chips(options: currencies.map { ($0, $0.rawValue) }, selection: $currency)

            VStack(alignment: .leading, spacing: Theme.Space.m) {
                periodControl
                Text(L.t("Прибыль", "Фоида")).font(.subheadline).foregroundStyle(Theme.Palette.textSecondary)
                Text(L.money(totals.profit, currency))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                    .accessibilityIdentifier("profit")
                HStack(spacing: Theme.Space.m) {
                    figure(L.t("Доход", "Даромад"), totals.income, Theme.Palette.successText)
                    figure(L.t("Расход", "Хароҷот"), totals.expense, Theme.Palette.dangerText)
                }
                InfoRow(title: L.t("Предоплаты", "Пешпардохтҳо"), value: L.money(advances, currency))
                InfoRow(title: L.t("Мне должны", "Ба ман қарздоранд"), value: L.money(totals.owedToMe, currency))
                InfoRow(title: L.t("Я должен", "Ман қарздорам"), value: L.money(totals.iOwe, currency))
            }
            .tartibCard()

            conversion(all, interval: interval)
            chart
            categories(records)

            VStack(alignment: .leading, spacing: Theme.Space.m) {
                TartibHeader(title: L.t("Операции", "Амалиётҳо"))
                TartibSearchBar(query: $query, prompt: L.t("Поиск операций", "Ҷустуҷӯи амалиётҳо"))
                if records.isEmpty {
                    TartibEmptyState(art: "ArtFinance", title: L.t("За этот период записей нет", "Дар ин давра сабт нест"),
                                     message: L.t("Копилка отдыхает под снегом.", "Хазина зери барф дам мегирад."))
                }
                ForEach(records) { row($0) }
            }
            .tartibCard()

            if !debts.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    TartibHeader(title: L.t("Открытые долги", "Қарзҳои кушода"))
                    ForEach(debts) { row($0) }
                }
                .tartibCard()
            }
            profitability
        }
        .toolbar {
            Menu {
                Button(L.t("Экспорт CSV (без шифрования)", "Содироти CSV (бе рамзгузорӣ)")) { exporting = true }
                Button(L.t("Импорт CSV", "Воридоти CSV")) { importing = true }
            } label: {
                Image(systemName: "square.and.arrow.up.on.square")
            }
            AddButton {
                var new = Money()
                new.currency = currency
                editing = new
            }
        }
        .sheet(item: $editing) { MoneyEditor(money: $0) }
        .fileExporter(isPresented: $exporting, document: CSVDocument(text: CSV.export(all)), contentType: .commaSeparatedText, defaultFilename: "tartib-finance") { _ in }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else {
                model.errorMessage = L.t("Файл не прочитан.", "Файл хонда нашуд.")
                return
            }
            pending = CSV.parse(String(decoding: data, as: UTF8.self), existing: model.all.money)
        }
        .alert(L.t("Импорт CSV", "Воридоти CSV"), isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            if let pending, !pending.added.isEmpty {
                Button(L.t("Добавить", "Илова кардан")) { model.importMoney(pending.added) }
            }
            Button(L.t("Отмена", "Бекор"), role: .cancel) {}
        } message: {
            if let pending {
                Text(L.t("Новых: \(pending.added.count). Уже есть: \(pending.duplicates). Не распознано: \(pending.invalid). Нужны столбцы date, kind, amount.",
                         "Нав: \(pending.added.count). Аллакай ҳаст: \(pending.duplicates). Шинохта нашуд: \(pending.invalid). Сутунҳои date, kind, amount лозиманд."))
            }
        }
    }

    private func shift(_ step: Int) {
        month = Calendar.current.date(byAdding: period == .year ? .year : .month, value: step, to: month)!
    }

    @ViewBuilder private var periodControl: some View {
        if period == .range {
            DatePicker(L.t("С", "Аз"), selection: $from, displayedComponents: .date)
            DatePicker(L.t("По", "То"), selection: $to, displayedComponents: .date)
        } else {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 32) }
                    .buttonStyle(PressStyle())
                Spacer()
                Text(month.formatted((period == .year ? Date.FormatStyle().year() : Date.FormatStyle().month(.wide).year()).locale(L.locale)))
                    .font(.headline)
                Spacer()
                Button { shift(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 32) }
                    .buttonStyle(PressStyle())
            }
        }
    }

    private func figure(_ title: String, _ amount: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(title).font(.footnote).foregroundStyle(Theme.Palette.textSecondary)
            Text(L.money(amount, currency)).font(.headline).monospacedDigit().foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(Theme.Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.Radius.control))
    }

    @ViewBuilder private func conversion(_ all: [Money], interval: DateInterval) -> some View {
        let totals = Logic.totals(all, in: interval)
        if totals[.USD] != nil {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                TartibHeader(title: L.t("Всего в сомони", "Ҳамагӣ бо сомонӣ"))
                HStack {
                    Text("1 USD =")
                    TextField("0", text: $rate).keyboardType(.decimalPad).multilineTextAlignment(.trailing).accessibilityIdentifier("usdRate")
                    Text("TJS")
                }
                if let value = Amount.parse(rate), value > 0 {
                    let usd = Double(totals[.USD]!.profit) * Double(value) / 100
                    InfoRow(title: L.t("Прибыль TJS и USD вместе", "Фоидаи TJS ва USD якҷо"),
                            value: L.money((totals[.TJS]?.profit ?? 0) + Int(usd.rounded()), .TJS))
                } else {
                    EmptyRow(text: L.t("Введите курс сами: приложение его не загружает.", "Қурбро худатон нависед: барнома онро аз интернет намегирад."))
                }
            }
            .tartibCard()
        }
    }

    private func row(_ item: Money) -> some View {
        Button { editing = item } label: { MoneyRow(money: item) }
            .buttonStyle(PressStyle())
            .contextMenu {
                if item.kind.isDebt && !item.settled {
                    Button(L.t("Закрыть долг", "Бастани қарз"), systemImage: "checkmark") {
                        var copy = item
                        copy.settled = true
                        model.save(copy)
                    }
                }
                Button(L.t("Удалить", "Нест кардан"), systemImage: "trash", role: .destructive) { model.trash(item) }
            }
    }

    /// Six months ending with the selected one, or the twelve months of the selected year.
    private var chart: some View {
        let calendar = Calendar.current
        let first = period == .year ? calendar.dateInterval(of: .year, for: month)!.start
            : calendar.date(byAdding: .month, value: -5, to: calendar.dateInterval(of: .month, for: period == .range ? to : month)!.start)!
        let points: [(month: Date, name: String, value: Double)] = (0..<(period == .year ? 12 : 6)).flatMap { offset -> [(month: Date, name: String, value: Double)] in
            let date = calendar.date(byAdding: .month, value: offset, to: first)!
            let totals = Logic.totals(model.data.money, in: calendar.dateInterval(of: .month, for: date)!)[currency] ?? Totals()
            return [(date, L.t("Доход", "Даромад"), Double(totals.income) / 100), (date, L.t("Расход", "Хароҷот"), Double(totals.expense) / 100)]
        }
        return TartibChart(title: L.t("Доход и расход", "Даромад ва хароҷот")) {
            Chart(Array(points.enumerated()), id: \.offset) { _, point in
                BarMark(x: .value("", point.month, unit: .month), y: .value("", point.value))
                    .cornerRadius(4)
                    .foregroundStyle(by: .value("", point.name))
                    .position(by: .value("", point.name))
            }
            .chartForegroundStyleScale([L.t("Доход", "Даромад"): Theme.Palette.accent, L.t("Расход", "Хароҷот"): Theme.Palette.softBlue])
            .frame(height: 184)
        }
    }

    @ViewBuilder private func categories(_ records: [Money]) -> some View {
        let spent = Dictionary(grouping: records.filter { $0.kind.isOutgoing }, by: \.category)
            .mapValues { $0.reduce(0) { $0 + $1.amount } }
            .sorted { $0.value > $1.value }
        if !spent.isEmpty {
            let shades = [0x315CEB, 0x5E86F5, 0x8AA8FA, 0xAFC5FF, 0xCBD9FF].map { Color(hex: UInt32($0)) }
            TartibChart(title: L.t("Расходы по категориям", "Хароҷот аз рӯйи категория")) {
                Chart(Array(spent.enumerated()), id: \.element.key) { index, item in
                    SectorMark(angle: .value("", item.value), innerRadius: .ratio(0.64), angularInset: 2)
                        .cornerRadius(4)
                        .foregroundStyle(shades[min(index, shades.count - 1)])
                }
                .frame(height: 168)
                ForEach(Array(spent.enumerated()), id: \.element.key) { index, item in
                    HStack(spacing: Theme.Space.s) {
                        Circle().fill(shades[min(index, shades.count - 1)]).frame(width: 8, height: 8)
                        InfoRow(title: item.key.label, value: L.money(item.value, currency))
                    }
                }
            }
        }
    }

    @ViewBuilder private var profitability: some View {
        let rows = model.data.projects.compactMap { project -> (Project, Int)? in
            let totals = Logic.totals(model.data.money.filter { $0.projectId == project.id })[currency]
            guard let totals, totals.income != 0 || totals.expense != 0 else { return nil }
            return (project, totals.profit)
        }
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                TartibHeader(title: L.t("Прибыльность проектов", "Фоиданокии лоиҳаҳо"))
                ForEach(rows.sorted { $0.1 > $1.1 }, id: \.0.id) { project, profit in
                    InfoRow(title: project.name, value: L.money(profit, currency))
                }
            }
            .tartibCard()
        }
    }
}
