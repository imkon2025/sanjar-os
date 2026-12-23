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

struct ClientsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var query = ""
    @State private var client: Client?

    private var clients: [Client] {
        model.data.clients
            .filter { Logic.matches(query, [$0.name, $0.company, $0.phone, $0.telegram, $0.instagram, $0.email, $0.notes]) }
            .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        ScreenList(title: L.t("Клиенты", "Муштариён")) {
            if clients.isEmpty { EmptyRow(text: L.t("Клиентов нет", "Муштарӣ нест")) }
            ForEach(clients) { item in
                NavigationLink(destination: ClientDetail(id: item.id)) {
                    InfoRow(title: item.name, subtitle: item.company, value: item.status.label)
                }
            }
        }
        .searchable(text: $query, prompt: L.t("Поиск", "Ҷустуҷӯ"))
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

            Section(L.t("Платежи", "Пардохтҳо")) {
                ForEach(Currency.allCases.filter { totals[$0] != nil }, id: \.self) { currency in
                    InfoRow(title: L.t("Получено", "Гирифта шуд"), value: L.money(totals[currency]!.income, currency))
                }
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
