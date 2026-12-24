import TartibData
import SwiftUI

struct IdeaEditor: View {
    let idea: Idea

    var body: some View {
        Editor(idea, title: L.t("Идея", "Идея"), isValid: { filled($0.title) }) { $idea in
            Section {
                TitleField(label: L.t("Название", "Ном"), text: $idea.title)
                LongField(label: L.t("Описание", "Тавсиф"), text: $idea.details)
                EnumPicker(label: L.t("Категория", "Категория"), selection: $idea.category)
                EnumPicker(label: L.t("Приоритет", "Аввалият"), selection: $idea.priority)
                EnumPicker(label: L.t("Статус", "Ҳолат"), selection: $idea.status)
                TextField(L.t("Теги через запятую", "Тегҳо бо вергул"), text: $idea.tags)
                TextField(L.t("Ссылка", "Пайванд"), text: $idea.link).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                if let url = URL(string: idea.link), url.scheme == "https" || url.scheme == "http" {
                    Link(L.t("Открыть ссылку", "Кушодани пайванд"), destination: url)
                }
            }
            AttachmentsSection(ownerId: idea.id, voice: true) { text in
                idea.details += (idea.details.isEmpty ? "" : "\n") + text
            }
            ConvertSection(idea: idea)
        }
    }
}

/// Turns an idea into a project, task or content item, after confirmation.
private struct ConvertSection: View {
    private enum Target { case project, task, content }

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let idea: Idea
    @State private var target: Target?

    var body: some View {
        if model.contains(idea.id) {
            Section(L.t("Превратить", "Табдил додан")) {
                Button(L.t("В проект", "Ба лоиҳа")) { target = .project }.accessibilityIdentifier("toProject")
                Button(L.t("В задачу", "Ба вазифа")) { target = .task }
                Button(L.t("В контент", "Ба контент")) { target = .content }
            }
            .confirmationDialog(L.t("Создать из этой идеи?", "Аз ин идея сохта шавад?"),
                                isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }), titleVisibility: .visible) {
                Button(L.t("Создать", "Сохтан")) { convert() }
            }
        }
    }

    private func convert() {
        switch target {
        case .project:
            var project = Project()
            project.name = idea.title
            project.details = idea.details
            project.status = .planning
            model.save(project)
        case .task:
            var task = TaskItem()
            task.title = idea.title
            task.details = idea.details
            model.save(task)
        case .content:
            var content = TartibData.Content()
            content.title = idea.title
            content.idea = idea.details
            model.save(content)
        case nil:
            return
        }
        var copy = idea
        copy.status = .inProgress
        model.save(copy)
        dismiss()
    }
}

struct IdeasView: View {
    private enum Filter: Hashable { case all, favorites, category(IdeaCategory) }

    @EnvironmentObject private var model: AppModel
    @State private var query = ""
    @State private var filter = Filter.all
    @State private var editing: Idea?

    private var ideas: [Idea] {
        model.data.ideas
            .filter { idea in
                switch filter {
                case .all: idea.status != .archived
                case .favorites: idea.favorite == true
                case .category(let category): idea.category == category
                }
            }
            .filter { Logic.matches(query, [$0.title, $0.details, $0.tags, $0.category.label]) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        TartibScreen(title: L.t("Идеи", "Идеяҳо")) {
            TartibSearchBar(query: $query)
            Chips(options: [(Filter.all, L.t("Все", "Ҳама")), (.favorites, L.t("Избранное", "Интихобшуда"))]
                + IdeaCategory.allCases.map { (Filter.category($0), $0.label) }, selection: $filter)
            if ideas.isEmpty {
                TartibEmptyState(art: "ArtIdea", title: L.t("Идей нет", "Идея нест"),
                                 message: L.t("Даже зимой идеи не должны замерзать.", "Ҳатто дар зимистон идеяҳо набояд ях банданд."),
                                 action: L.t("Добавить идею", "Илова кардани идея")) { editing = Idea() }
            }
            ForEach(ideas) { item in
                HStack(spacing: Theme.Space.m) {
                    Button { editing = item } label: {
                        InfoRow(title: item.title,
                                subtitle: [item.category.label, item.status.label, item.tags].filter { !$0.isEmpty }.joined(separator: ", "))
                    }
                    .buttonStyle(PressStyle())
                    Button {
                        var copy = item
                        copy.favorite = item.favorite != true
                        Haptic.tap()
                        model.save(copy)
                    } label: {
                        Image(systemName: item.favorite == true ? "star.fill" : "star")
                            .symbolEffect(.bounce, value: item.favorite == true)
                            .contentTransition(.symbolEffect(.replace))
                            .font(.title3)
                            .foregroundStyle(item.favorite == true ? Theme.Palette.warning : Theme.Palette.softBlue)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(L.t("Избранное", "Интихобшуда"))
                    .buttonStyle(PressStyle())
                    .accessibilityIdentifier("favorite-\(item.title)")
                }
                .tartibCard()
            }
        }
        .toolbar { AddButton { editing = Idea() } }
        .sheet(item: $editing) { IdeaEditor(idea: $0) }
    }
}
