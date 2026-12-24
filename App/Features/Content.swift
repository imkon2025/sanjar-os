import Charts
import TartibData
import SwiftUI

struct ContentEditor: View {
    let content: TartibData.Content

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
    private enum Mode: CaseIterable { case board, calendar, stats }

    @EnvironmentObject private var model: AppModel
    @State private var mode = Mode.board
    @State private var type: ContentType?
    @State private var query = ""
    @State private var month = Date()
    @State private var selected = Date()
    @State private var editing: TartibData.Content?

    private var items: [TartibData.Content] {
        model.data.contents
            .filter { type == nil || $0.type == type }
            .filter { Logic.matches(query, [$0.title, $0.idea, $0.script, $0.caption, $0.hashtags]) }
    }

    var body: some View {
        TartibScreen(title: L.t("Контент", "Контент")) {
            TartibSearchBar(query: $query)
            Button { editing = TartibData.Content() } label: {
                HStack {
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text(L.t("Новая идея", "Идеяи нав")).font(.title3.weight(.semibold))
                        Text(L.t("Reels, сценарий, Stories, пост", "Reels, сенария, Stories, пост")).font(.subheadline)
                    }
                    Spacer()
                    Sticker(name: "ArtContent", height: 72, pokes: false)
                }
                .foregroundStyle(.white)
                .padding(Theme.Space.l)
                .background(Theme.hero, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            }
            .buttonStyle(PressStyle())

            Picker("", selection: $mode) {
                Text(L.t("Доска", "Тахта")).tag(Mode.board)
                Text(L.t("Календарь", "Тақвим")).tag(Mode.calendar)
                Text(L.t("Итоги", "Омор")).tag(Mode.stats)
            }
            .pickerStyle(.segmented)

            switch mode {
            case .board:
                Chips(options: [(ContentType?.none, L.t("Все", "Ҳама"))] + ContentType.allCases.map { (ContentType?.some($0), $0.label) }, selection: $type)
                if items.isEmpty { TartibEmptyState(art: "ArtContent", title: L.t("Контента нет", "Контент нест")) }
                else { board }
            case .calendar:
                let calendar = Calendar.tartib
                MonthGrid(month: $month, selected: $selected, busy: Set(items.compactMap { $0.publishDate.map { calendar.startOfDay(for: $0) } }))
                let day = items.filter { $0.publishDate.map { calendar.isDate($0, inSameDayAs: selected) } ?? false }
                if day.isEmpty { EmptyRow(text: L.t("В этот день публикаций нет", "Дар ин рӯз нашр нест")) }
                ForEach(day) { card($0) }
                let undated = items.filter { $0.publishDate == nil }
                if !undated.isEmpty {
                    TartibHeader(title: L.t("Без даты", "Бе сана"))
                    ForEach(undated) { card($0) }
                }
            case .stats:
                stats
            }
        }
        .toolbar { AddButton { editing = TartibData.Content() } }
        .sheet(item: $editing) { ContentEditor(content: $0) }
    }

    /// One column per production stage, in order.
    private var board: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: Theme.Space.m) {
                ForEach(ContentStatus.allCases, id: \.self) { status in
                    let group = items.filter { $0.status == status }
                    VStack(alignment: .leading, spacing: Theme.Space.m) {
                        HStack {
                            Text(status.label).font(.subheadline.weight(.semibold))
                            Spacer()
                            Text("\(group.count)").font(.subheadline).monospacedDigit().foregroundStyle(Theme.Palette.textSecondary)
                        }
                        ForEach(group) { card($0) }
                    }
                    .padding(Theme.Space.m)
                    .frame(width: 248, alignment: .topLeading)
                    .background(Theme.Palette.lightBlue.opacity(0.5), in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                }
            }
            .padding(.bottom, Theme.Space.l)
        }
    }

    private func card(_ item: TartibData.Content) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.s) {
            Button { editing = item } label: {
                InfoRow(title: item.title, subtitle: [item.type.label, item.publishDate.map { L.date($0) }, model.clientName(item.clientId) ?? model.projectName(item.projectId)].compactMap { $0 }.joined(separator: ", "))
            }
            .buttonStyle(PressStyle())
            if item.status != .published {
                Button { advance(item) } label: { Image(systemName: "arrow.right.circle.fill").font(.title2) }
                    .accessibilityLabel(L.t("Дальше", "Қадами оянда"))
                    .buttonStyle(PressStyle())
            }
        }
        .tartibCard(padding: Theme.Space.m)
        .contextMenu {
            ForEach(ContentStatus.allCases, id: \.self) { status in
                Button(status.label) { move(item, to: status) }
            }
        }
    }

    private func advance(_ item: TartibData.Content) {
        let all = ContentStatus.allCases
        move(item, to: all[all.firstIndex(of: item.status)! + 1])
    }

    private func move(_ item: TartibData.Content, to status: ContentStatus) {
        var copy = item
        copy.status = status
        if status == .published, copy.publishDate == nil { copy.publishDate = Date() }
        Haptic.tap()
        model.save(copy)
    }

    @ViewBuilder private var stats: some View {
        let published = model.data.contents.filter { $0.status == .published }
        let months = Dictionary(grouping: published.filter { $0.publishDate != nil }) {
            Calendar.current.dateInterval(of: .month, for: $0.publishDate!)!.start
        }
        VStack(spacing: Theme.Space.m) {
            InfoRow(title: L.t("Опубликовано", "Нашршуда"), value: "\(published.count)")
            InfoRow(title: L.t("Просмотры", "Тамошо"), value: "\(published.reduce(0) { $0 + $1.views })")
            InfoRow(title: L.t("Охват", "Фарогирӣ"), value: "\(published.reduce(0) { $0 + $1.reach })")
            InfoRow(title: L.t("Вовлечения", "Ҷалбшавӣ"), value: "\(published.reduce(0) { $0 + $1.engagement })")
            if let best = published.max(by: { $0.views < $1.views }), best.views > 0 {
                InfoRow(title: L.t("Лучшая публикация", "Беҳтарин нашр"), subtitle: best.title, value: "\(best.views)")
            }
        }
        .tartibCard()
        if !months.isEmpty {
            TartibChart(title: L.t("Просмотры по месяцам", "Тамошо аз рӯйи моҳ")) {
                Chart(months.keys.sorted().suffix(6), id: \.self) { month in
                    BarMark(x: .value("", month, unit: .month), y: .value("", months[month]!.reduce(0) { $0 + $1.views }))
                        .foregroundStyle(Theme.Palette.accent)
                }
                .frame(height: 200)
            }
        }
    }
}
