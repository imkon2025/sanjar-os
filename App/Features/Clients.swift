import TartibData
import SwiftUI

struct ClientEditor: View {
    let client: Client

    var body: some View {
        Editor(client, title: L.t("Клиент", "Муштарӣ"), isValid: { filled($0.name) }) { $client in
            Section {
                TitleField(label: L.t("Имя и фамилия", "Ному насаб"), text: $client.name)
                TextField(L.t("Компания", "Ширкат"), text: $client.company)
                EnumPicker(label: L.t("Статус", "Ҳолат"), selection: $client.status)
                OptionalDate(label: L.t("Сотрудничаем с", "Оғози ҳамкорӣ"), date: $client.since)
            }
            Section {
                TextField(L.t("Телефон", "Телефон"), text: $client.phone).keyboardType(.phonePad)
                TextField("Telegram", text: $client.telegram).textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("Instagram", text: $client.instagram).textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("Email", text: $client.email).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField(L.t("Адрес", "Суроға"), text: $client.address)
            }
            Section { LongField(label: L.t("Заметки", "Ёддоштҳо"), text: $client.notes) }
        }
    }
}

extension Client {
    var initial: String { String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased() }
}

struct ClientsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var query = ""
    @State private var status: ClientStatus?
    @State private var client: Client?

    private var clients: [Client] {
        model.data.clients
            .filter { status == nil || $0.status == status }
            .filter { Logic.matches(query, [$0.name, $0.company, $0.phone, $0.telegram, $0.instagram, $0.email, $0.notes]) }
            .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        TartibScreen(title: L.t("Клиенты", "Муштариён")) {
            TartibSearchBar(query: $query)
            if !model.data.clients.isEmpty {
                HStack(spacing: Theme.Space.l) {
                    Image(systemName: "person.2.fill").font(.title)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("\(model.data.clients.count)").font(.largeTitle.weight(.bold)).monospacedDigit()
                        Text(L.t("Всего клиентов", "Ҳамагӣ муштариён")).font(.subheadline)
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(Theme.Space.xl)
                .background(Theme.hero, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                Chips(options: [(ClientStatus?.none, L.t("Все", "Ҳама"))] + ClientStatus.allCases.map { (ClientStatus?.some($0), $0.label) }, selection: $status)
            }
            if clients.isEmpty {
                TartibEmptyState(art: "ArtClients", title: L.t("Клиентов нет", "Муштарӣ нест"),
                                 message: L.t("Тёплое знакомство начинается с первой записи.", "Шиносоии гарм аз сабти аввал оғоз мешавад."),
                                 action: L.t("Добавить клиента", "Илова кардани муштарӣ")) { client = Client() }
            }
            ForEach(clients) { item in
                NavigationLink(destination: ClientDetail(id: item.id)) {
                    HStack(spacing: Theme.Space.l) {
                        Text(item.initial)
                            .font(.title2.weight(.semibold)).foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                            .background(Theme.hero, in: Circle())
                        InfoRow(title: item.name, subtitle: [item.company, item.phone].filter { !$0.isEmpty }.joined(separator: ", "))
                        Text(item.status.label)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(item.status == .active ? Theme.Palette.successText : Theme.Palette.textSecondary)
                            .padding(.horizontal, Theme.Space.s).padding(.vertical, Theme.Space.xs)
                            .background((item.status == .active ? Theme.Palette.success : Theme.Palette.textSecondary).opacity(0.14), in: Capsule())
                    }
                    .tartibCard()
                }
                .buttonStyle(PressStyle())
            }
        }
        .toolbar { AddButton { client = Client() } }
        .sheet(item: $client) { ClientEditor(client: $0) }
    }
}

struct ClientDetail: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var editing: Client?
    @State private var note: Interaction?
    @State private var money: Money?
    @State private var event: Event?
    @State private var invoicing = false

    var body: some View {
        if let client = model.data.clients.first(where: { $0.id == id }) {
            content(client)
        } else {
            Color.clear.onAppear { dismiss() }
        }
    }

    private func content(_ client: Client) -> some View {
        let notes = model.data.interactions.filter { $0.clientId == id }.sorted { $0.date > $1.date }
        let projects = model.data.projects.filter { $0.clientId == id }
        let records = model.data.money.filter { $0.clientId == id }.sorted { $0.date > $1.date }
        let meetings = model.data.events.filter { $0.clientId == id }.sorted { $0.start > $1.start }
        let totals = Logic.totals(records)

        return ScreenList(title: client.name) {
            Section(L.t("Контакты", "Тамос")) {
                if !client.company.isEmpty { InfoRow(title: L.t("Компания", "Ширкат"), value: client.company) }
                contact(L.t("Телефон", "Телефон"), client.phone, "tel:" + client.phone.filter { "+0123456789".contains($0) })
                contact("Telegram", client.telegram, "https://t.me/" + client.telegram.replacingOccurrences(of: "@", with: ""))
                contact("Instagram", client.instagram, "https://instagram.com/" + client.instagram.replacingOccurrences(of: "@", with: ""))
                contact("Email", client.email, "mailto:" + client.email)
                if !client.address.isEmpty { InfoRow(title: L.t("Адрес", "Суроға"), value: client.address) }
                InfoRow(title: L.t("Статус", "Ҳолат"), value: client.status.label)
                if let since = client.since { InfoRow(title: L.t("Сотрудничаем с", "Оғози ҳамкорӣ"), value: L.date(since)) }
                if !client.notes.isEmpty { Text(client.notes) }
            }

            Section(L.t("История", "Таърих")) {
                ForEach(notes) { item in
                    Button { note = item } label: { InfoRow(title: item.text, subtitle: "\(item.kind.label), \(L.date(item.date))") }
                }
                Button(L.t("Добавить в историю", "Илова ба таърих")) {
                    var new = Interaction()
                    new.clientId = id
                    note = new
                }
                .accessibilityIdentifier("addHistory")
            }

            Section(L.t("Проекты", "Лоиҳаҳо")) {
                if projects.isEmpty { EmptyRow(text: L.t("Проектов нет", "Лоиҳа нест")) }
                ForEach(projects) { item in
                    NavigationLink(destination: ProjectDetail(id: item.id)) { InfoRow(title: item.name, value: item.status.label) }
                }
            }

            // Price is the budget of the client's projects; the rest comes from the payments below.
            Section(L.t("Расчёты", "Ҳисобу китоб")) {
                ForEach(Currency.allCases.filter { c in totals[c] != nil || projects.contains { $0.currency == c && $0.budget > 0 } }, id: \.self) { currency in
                    let price = projects.filter { $0.currency == currency }.reduce(0) { $0 + $1.budget }
                    let received = totals[currency]?.income ?? 0
                    let advance = records.filter { $0.kind == .advance && $0.currency == currency }.reduce(0) { $0 + $1.amount }
                    if price > 0 { InfoRow(title: L.t("Стоимость услуг", "Нархи хизматрасонӣ"), value: L.money(price, currency)) }
                    InfoRow(title: L.t("Получено", "Гирифта шуд"), value: L.money(received, currency))
                    if advance > 0 { InfoRow(title: L.t("Из них предоплата", "Аз он пешпардохт"), value: L.money(advance, currency)) }
                    if price > 0 { InfoRow(title: L.t("Остаток оплаты", "Бақияи пардохт"), value: L.money(max(price - received, 0), currency)) }
                    if let owed = totals[currency]?.owedToMe, owed > 0 {
                        InfoRow(title: L.t("Долг клиента", "Қарзи муштарӣ"), value: L.money(owed, currency), valueColor: Theme.Palette.dangerText)
                    }
                }
                if totals.isEmpty && !projects.contains(where: { $0.budget > 0 }) {
                    EmptyRow(text: L.t("Укажите бюджет проекта или добавьте платёж.", "Буҷети лоиҳаро нависед ё пардохт илова кунед."))
                }
            }

            Section(L.t("Платежи", "Пардохтҳо")) {
                ForEach(records) { item in Button { money = item } label: { MoneyRow(money: item) } }
                Button(L.t("Добавить платёж", "Илова кардани пардохт")) {
                    var new = Money()
                    new.clientId = id
                    new.kind = .income
                    new.category = .client
                    money = new
                }
            }

            Section {
                Button(L.t("Выставить счёт (PDF)", "Ҳисоб-фактура (PDF)")) { invoicing = true }
                    .accessibilityIdentifier("invoice")
            }

            Section(L.t("Встречи", "Вохӯриҳо")) {
                ForEach(meetings) { item in Button { event = item } label: { InfoRow(title: item.title, subtitle: L.date(item.start, time: true)) } }
                Button(L.t("Запланировать встречу", "Ба нақша гирифтани вохӯрӣ")) {
                    var new = Event()
                    new.clientId = id
                    event = new
                }
            }

            AttachmentsSection(ownerId: id)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button(L.t("Изменить", "Таҳрир")) { editing = client }.accessibilityIdentifier("edit")
        }
        .sheet(item: $editing) { ClientEditor(client: $0) }
        .sheet(isPresented: $invoicing) { InvoiceView(client: client) }
        .sheet(item: $money) { MoneyEditor(money: $0) }
        .sheet(item: $event) { EventEditor(event: $0) }
        .sheet(item: $note) { item in
            Editor(item, title: L.t("Запись", "Сабт"), isValid: { filled($0.text) }) { $note in
                EnumPicker(label: L.t("Тип", "Намуд"), selection: $note.kind)
                DatePicker(L.t("Дата", "Сана"), selection: $note.date, displayedComponents: .date)
                TitleField(label: L.t("Что произошло", "Чӣ шуд"), text: $note.text)
            }
        }
    }

    @ViewBuilder private func contact(_ label: String, _ value: String, _ address: String) -> some View {
        if !value.isEmpty {
            if let url = URL(string: address) {
                Link(destination: url) { InfoRow(title: label, value: value, valueColor: Theme.Palette.accentText) }
            } else {
                InfoRow(title: label, value: value)
            }
        }
    }
}
