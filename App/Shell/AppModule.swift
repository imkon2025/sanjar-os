/// The eight modules of SANJAR OS and the stage in which each one is built.
enum AppModule: String, CaseIterable, Identifiable {
    case today, projects, clients, content, ideas, finance, calendar, ai

    var id: String { rawValue }
    var titleKey: String { "module.\(rawValue)" }

    var symbol: String {
        switch self {
        case .today: "sun.max"
        case .projects: "folder"
        case .clients: "person.2"
        case .content: "film"
        case .ideas: "lightbulb"
        case .finance: "banknote"
        case .calendar: "calendar"
        case .ai: "sparkle.magnifyingglass"
        }
    }

    var stage: Int {
        switch self {
        case .today, .projects, .clients, .ideas, .calendar: 3
        case .content, .finance: 4
        case .ai: 5
        }
    }
}
