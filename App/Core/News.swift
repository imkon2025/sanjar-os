import Foundation

/// The creator's announcement, read from a public repository. The app only downloads; nothing is sent.
/// It is written with the admin page kept in the same repository.
struct News: Equatable {
    var id: String
    var title: String
    var text: String
    var color = "green"
    /// A year, a number or an emoji drawn large beside the text.
    var mark = ""

    private static let url = "https://raw.githubusercontent.com/imkon2025/tartib-news/main/news.json"

    private struct File: Decodable {
        struct Words: Decodable {
            var title: String?
            var text: String?
        }
        var id: String?
        var color: String?
        var mark: String?
        var tg: Words?
        var ru: Words?
    }

    /// The message in the current language, or in the other one. Nil when there is none.
    static func read(_ data: Data, language: String) -> News? {
        guard let file = try? JSONDecoder().decode(File.self, from: data), let id = file.id else { return nil }
        for words in language == "ru" ? [file.ru, file.tg] : [file.tg, file.ru] {
            let title = String((words?.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
            let text = String((words?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(400))
            if !title.isEmpty || !text.isEmpty {
                return News(id: id, title: title, text: text, color: file.color ?? "green", mark: String((file.mark ?? "").prefix(4)))
            }
        }
        return nil
    }

    static func fetch(language: String) async -> News? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uitest") {
            return ProcessInfo.processInfo.environment["news"].map { News(id: "test", title: $0, text: "Бубинед, чӣ нав шуд.", mark: "27") }
        }
        #endif
        guard let url = URL(string: url) else { return nil }
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        // Ephemeral: no cookies and nothing kept on disk.
        guard let (data, response) = try? await URLSession(configuration: .ephemeral).data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200, data.count < 20_000 else { return nil }
        return read(data, language: language)
    }
}
