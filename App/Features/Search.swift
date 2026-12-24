import TartibData
import SwiftUI

enum SearchHit: Identifiable {
    case task(TaskItem), project(Project), client(Client), idea(Idea), content(TartibData.Content), money(Money), event(Event)

    var id: String {
        switch self {
        case .task(let x): x.id
        case .project(let x): x.id
        case .client(let x): x.id
        case .idea(let x): x.id
        case .content(let x): x.id
        case .money(let x): x.id
        case .event(let x): x.id
        }
    }

    var title: String {
        switch self {
        case .task(let x): x.title
        case .project(let x): x.name
        case .client(let x): x.name
        case .idea(let x): x.title
        case .content(let x): x.title
        case .money(let x): x.note.isEmpty ? x.category.label : x.note
        case .event(let x): x.title
        }
    }

    var kind: String {
        switch self {
        case .task: L.t("Задача", "Вазифа")
        case .project: L.t("Проект", "Лоиҳа")
        case .client: L.t("Клиент", "Муштарӣ")
        case .idea: L.t("Идея", "Идея")
        case .content: L.t("Контент", "Контент")
        case .money(let x): x.kind.label + ", " + L.money(x.amount, x.currency)
        case .event: L.t("Событие", "Чорабинӣ")
        }
    }

    static func find(_ query: String, in data: Dataset) -> [SearchHit] {
        guard filled(query) else { return [] }
        func match(_ fields: String...) -> Bool { Logic.matches(query, fields) }
        var result: [SearchHit] = []
        result += data.tasks.filter { match($0.title, $0.details, $0.category) }.map(SearchHit.task)
        result += data.projects.filter { match($0.name, $0.details, $0.notes) }.map(SearchHit.project)
        result += data.clients.filter { c in
            let history = data.interactions.filter { $0.clientId == c.id }.map(\.text).joined(separator: " ")
            return match(c.name, c.company, c.phone, c.telegram, c.instagram, c.email, c.notes, history)
        }.map(SearchHit.client)
        result += data.ideas.filter { match($0.title, $0.details, $0.tags) }.map(SearchHit.idea)
        result += data.contents.filter { match($0.title, $0.idea, $0.script, $0.caption, $0.hashtags) }.map(SearchHit.content)
        result += data.money.filter { match($0.note, $0.category.label, $0.kind.label) }.map(SearchHit.money)
        result += data.events.filter { match($0.title, $0.notes, $0.location) }.map(SearchHit.event)
        return result
    }
}

/// Search results that open the matching record.
struct HitRows: View {
    let hits: [SearchHit]
    @State private var open: SearchHit?

    var body: some View {
        ForEach(hits) { hit in
            row(hit)
                // One sheet per row would otherwise react to the same state.
                .sheet(item: Binding(get: { open?.id == hit.id ? open : nil }, set: { open = $0 })) { editor($0) }
        }
    }

    @ViewBuilder private func row(_ hit: SearchHit) -> some View {
        switch hit {
        case .project(let project):
            NavigationLink(destination: ProjectDetail(id: project.id)) { InfoRow(title: hit.title, subtitle: hit.kind) }
        case .client(let client):
            NavigationLink(destination: ClientDetail(id: client.id)) { InfoRow(title: hit.title, subtitle: hit.kind) }
        default:
            Button { open = hit } label: { InfoRow(title: hit.title, subtitle: hit.kind) }
                .buttonStyle(PressStyle())
        }
    }

    @ViewBuilder private func editor(_ hit: SearchHit) -> some View {
        switch hit {
        case .task(let x): TaskEditor(task: x)
        case .idea(let x): IdeaEditor(idea: x)
        case .content(let x): ContentEditor(content: x)
        case .money(let x): MoneyEditor(money: x)
        case .event(let x): EventEditor(event: x)
        case .project(let x): ProjectEditor(project: x)
        case .client(let x): ClientEditor(client: x)
        }
    }
}

struct SearchView: View {
    @EnvironmentObject private var model: AppModel
    @State private var query = ""

    var body: some View {
        let hits = SearchHit.find(query, in: model.data)
        ScreenList(title: L.t("Поиск", "Ҷустуҷӯ")) {
            TextField(L.t("Что найти", "Чиро ёбем"), text: $query).accessibilityIdentifier("searchField")
            if filled(query) && hits.isEmpty { TartibEmptyState(art: "ArtSearch", title: L.t("Ничего не найдено", "Чизе ёфт нашуд")) }
            HitRows(hits: hits)
        }
    }
}
