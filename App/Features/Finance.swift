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
                valueColor: money.kind.isIncoming ? Theme.Palette.success : Theme.Palette.textPrimary)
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
    @EnvironmentObject private var model: AppModel
    @State private var month = Date()
    @State private var currency = Currency.TJS
    @State private var query = ""
    @State private var editing: Money?
    @State private var exporting = false
    @State private var importing = false
    @State private var pending: CSV.Import?

    private var interval: DateInterval { Calendar.current.dateInterval(of: .month, for: month)! }

    var body: some View {
        let all = model.data.money
        let totals = Logic.totals(all, in: interval)[currency] ?? Totals()
        let records = all
            .filter { $0.currency == currency && !$0.kind.isDebt && $0.date >= interval.start && $0.date < interval.end }
            .filter { Logic.matches(query, [$0.note, $0.category.label, $0.kind.label, model.clientName($0.clientId) ?? "", model.projectName($0.projectId) ?? ""]) }
            .sorted { $0.date > $1.date }
        let debts = all.filter { $0.currency == currency && $0.kind.isDebt && !$0.settled }.sorted { $0.date < $1.date }

        ScreenList(title: L.t("Финансы", "Молия")) {
            Section {
                Picker(L.t("Валюта", "Асъор"), selection: $currency) {
                    ForEach(Currency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                HStack {
                    Button { shift(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 32) }
                    Spacer()
                    Text(month.formatted(.dateTime.month(.wide).year().locale(L.locale)))
                    Spacer()
                    Button { shift(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 32) }
                }
                .buttonStyle(.borderless)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text(L.t("Прибыль за месяц", "Фоидаи моҳ")).foregroundStyle(Theme.Palette.textSecondary)
                    Text(L.money(totals.profit, currency))
                        .font(.largeTitle.weight(.medium))
                        .monospacedDigit()
                        .accessibilityIdentifier("profit")
                }
                InfoRow(title: L.t("Доход", "Даромад"), value: L.money(totals.income, currency))
                InfoRow(title: L.t("Расход", "Хароҷот"), value: L.money(totals.expense, currency))
                InfoRow(title: L.t("Мне должны", "Ба ман қарздоранд"), value: L.money(totals.owedToMe, currency))
                InfoRow(title: L.t("Я должен", "Ман қарздорам"), value: L.money(totals.iOwe, currency))
            }

            chart

            Section(L.t("Операции", "Амалиётҳо")) {
                if records.isEmpty { EmptyRow(text: L.t("За этот месяц записей нет", "Дар ин моҳ сабт нест")) }
                ForEach(records) { item in row(item) }
            }

            if !debts.isEmpty {
                Section(L.t("Открытые долги", "Қарзҳои кушода")) {
                    ForEach(debts) { item in
                        row(item).swipeActions(edge: .leading) {
                            Button(L.t("Закрыть", "Бастан")) {
                                var copy = item
                                copy.settled = true
                                model.save(copy)
                            }
                            .tint(Theme.Palette.accentFill)
                        }
                    }
                }
            }

            categories(records)
            profitability
        }
        .searchable(text: $query, prompt: L.t("Поиск операций", "Ҷустуҷӯи амалиётҳо"))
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

    private func shift(_ months: Int) {
        month = Calendar.current.date(byAdding: .month, value: months, to: month)!
    }

    private func row(_ item: Money) -> some View {
        Button { editing = item } label: { MoneyRow(money: item) }
            .swipeActions { Button(L.t("Удалить", "Нест кардан"), role: .destructive) { model.trash(item) } }
    }

    /// Six months ending with the selected one.
    private var chart: some View {
        let calendar = Calendar.current
        let points: [(month: Date, name: String, value: Double)] = (-5...0).flatMap { offset -> [(month: Date, name: String, value: Double)] in
            let date = calendar.date(byAdding: .month, value: offset, to: interval.start)!
            let totals = Logic.totals(model.data.money, in: calendar.dateInterval(of: .month, for: date)!)[currency] ?? Totals()
            return [(date, L.t("Доход", "Даромад"), Double(totals.income) / 100), (date, L.t("Расход", "Хароҷот"), Double(totals.expense) / 100)]
        }
        return Section(L.t("6 месяцев", "6 моҳ")) {
            Chart(Array(points.enumerated()), id: \.offset) { _, point in
                BarMark(x: .value("", point.month, unit: .month), y: .value("", point.value))
                    .foregroundStyle(by: .value("", point.name))
                    .position(by: .value("", point.name))
            }
            .chartForegroundStyleScale([L.t("Доход", "Даромад"): Theme.Palette.accent, L.t("Расход", "Хароҷот"): Theme.Palette.textSecondary])
            .frame(height: 200)
        }
    }

    @ViewBuilder private func categories(_ records: [Money]) -> some View {
        let spent = Dictionary(grouping: records.filter { $0.kind.isOutgoing }, by: \.category)
            .mapValues { $0.reduce(0) { $0 + $1.amount } }
        if !spent.isEmpty {
            Section(L.t("Расходы по категориям", "Хароҷот аз рӯйи категория")) {
                ForEach(spent.sorted { $0.value > $1.value }, id: \.key) { category, amount in
                    InfoRow(title: category.label, value: L.money(amount, currency))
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
            Section(L.t("Прибыльность проектов", "Фоиданокии лоиҳаҳо")) {
                ForEach(rows.sorted { $0.1 > $1.1 }, id: \.0.id) { project, profit in
                    InfoRow(title: project.name, value: L.money(profit, currency))
                }
            }
        }
    }
}
