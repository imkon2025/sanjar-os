import Charts
import SanjarData
import SwiftUI

struct ContentEditor: View {
    let content: SanjarData.Content

    var body: some View {
        Editor(content, title: L.t("Контент", "Контент"), isValid: { filled($0.title) }) { $item in
            Section {
                TitleField(label: L.t("Название", "Ном"), text: $item.title)
                EnumPicker(label: L.t("Тип", "Намуд"), selection: $item.type)
                TextField(L.t("Платформа", "Платформа"), text: $item.platform)
                EnumPicker(label: L.t("Этап", "Марҳила"), selection: $item.status)
                OptionalDate(label: L.t("Дата публикации", "Санаи нашр"), date: $item.publishDate, components: [.date, .hourAndMinute])
                ProjectPicker(selection: $item.projectId)
                ClientPicker(selection: $item.clientId)
            }
            Section(L.t("Текст", "Матн")) {
                LongField(label: L.t("Идея", "Идея"), text: $item.idea)
                LongField(label: L.t("Сценарий", "Сенария"), text: $item.script)
                LongField(label: L.t("Подпись", "Навишта"), text: $item.caption)
                LongField(label: L.t("Хэштеги", "Ҳэштегҳо"), text: $item.hashtags)
            }
            Section(L.t("Результаты (вводятся вручную)", "Натиҷаҳо (дастӣ ворид мешаванд)")) {
                CountField(label: L.t("Просмотры", "Тамошо"), value: $item.views)
                CountField(label: L.t("Охват", "Фарогирӣ"), value: $item.reach)
                CountField(label: L.t("Вовлечения", "Ҷалбшавӣ"), value: $item.engagement)
            }
            // The cover image is one of the attachments.
            AttachmentsSection(ownerId: item.id)
        }
    }
}

struct ContentStudioView: View {
    private enum Mode: CaseIterable { case workflow, plan, stats }

    @EnvironmentObject private var model: AppModel
    @State private var mode = Mode.workflow
    @State private var query = ""
    @State private var editing: SanjarData.Content?

    private var items: [SanjarData.Content] {
        model.data.contents.filter { Logic.matches(query, [$0.title, $0.idea, $0.script, $0.caption, $0.hashtags]) }
    }

    var body: some View {
        ScreenList(title: L.t("Контент", "Контент")) {
            Picker("", selection: $mode) {
                Text(L.t("Этапы", "Марҳилаҳо")).tag(Mode.workflow)
                Text(L.t("План", "Нақша")).tag(Mode.plan)
                Text(L.t("Итоги", "Омор")).tag(Mode.stats)
            }
            .pickerStyle(.segmented)

            if model.data.contents.isEmpty { EmptyRow(text: L.t("Контента нет", "Контент нест")) }
            switch mode {
            case .workflow:
                ForEach(ContentStatus.allCases, id: \.self) { status in
                    let group = items.filter { $0.status == status }
                    if !group.isEmpty {
                        Section("\(status.label), \(group.count)") { ForEach(group) { row($0) } }
                    }
                }
            case .plan:
                Section(L.t("По дате публикации", "Аз рӯйи санаи нашр")) {
                    ForEach(items.filter { $0.publishDate != nil }.sorted { $0.publishDate! < $1.publishDate! }) { row($0) }
                }
                Section(L.t("Без даты", "Бе сана")) {
                    ForEach(items.filter { $0.publishDate == nil }) { row($0) }
                }
            case .stats:
                stats
            }
        }
        .searchable(text: $query, prompt: L.t("Поиск", "Ҷустуҷӯ"))
        .toolbar { AddButton { editing = SanjarData.Content() } }
        .sheet(item: $editing) { ContentEditor(content: $0) }
    }

    private func row(_ item: SanjarData.Content) -> some View {
        Button { editing = item } label: {
            InfoRow(title: item.title, subtitle: [item.type.label, item.publishDate.map { L.date($0) }, model.clientName(item.clientId)].compactMap { $0 }.joined(separator: ", "))
        }
        .swipeActions(edge: .leading) {
            if item.status != .published {
                Button(L.t("Дальше", "Қадами оянда")) {
                    var copy = item
                    let all = ContentStatus.allCases
                    copy.status = all[all.firstIndex(of: item.status)! + 1]
                    if copy.status == .published, copy.publishDate == nil { copy.publishDate = Date() }
                    model.save(copy)
                }
                .tint(Theme.Palette.accentFill)
            }
        }
    }

    @ViewBuilder private var stats: some View {
        let published = model.data.contents.filter { $0.status == .published }
        let months = Dictionary(grouping: published.filter { $0.publishDate != nil }) {
            Calendar.current.dateInterval(of: .month, for: $0.publishDate!)!.start
        }
        Section {
            InfoRow(title: L.t("Опубликовано", "Нашршуда"), value: "\(published.count)")
            InfoRow(title: L.t("Просмотры", "Тамошо"), value: "\(published.reduce(0) { $0 + $1.views })")
            InfoRow(title: L.t("Охват", "Фарогирӣ"), value: "\(published.reduce(0) { $0 + $1.reach })")
            InfoRow(title: L.t("Вовлечения", "Ҷалбшавӣ"), value: "\(published.reduce(0) { $0 + $1.engagement })")
            if let best = published.max(by: { $0.views < $1.views }), best.views > 0 {
                InfoRow(title: L.t("Лучшая публикация", "Беҳтарин нашр"), subtitle: best.title, value: "\(best.views)")
            }
        }
        if !months.isEmpty {
            Section(L.t("Просмотры по месяцам", "Тамошо аз рӯйи моҳ")) {
                Chart(months.keys.sorted().suffix(6), id: \.self) { month in
                    BarMark(x: .value("", month, unit: .month), y: .value("", months[month]!.reduce(0) { $0 + $1.views }))
                        .foregroundStyle(Theme.Palette.accent)
                }
                .frame(height: 200)
            }
        }
    }
}
