import Foundation

/// The creator's announcement, read from a public repository. The app only downloads; nothing is sent.
enum News {
    private static let base = "https://raw.githubusercontent.com/imkon2025/tartib-news/main/"

    /// The message in the current language, or in the other one. Empty when there is none or there is no internet.
    static func fetch(language: String) async -> String {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uitest") { return ProcessInfo.processInfo.environment["news"] ?? "" }
        #endif
        for file in language == "ru" ? ["ru.txt", "tg.txt"] : ["tg.txt", "ru.txt"] {
            let text = await download(file)
            if !text.isEmpty { return text }
        }
        return ""
    }

    private static func download(_ file: String) async -> String {
        guard let url = URL(string: base + file) else { return "" }
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        // Ephemeral: no cookies and nothing kept on disk.
        guard let (data, response) = try? await URLSession(configuration: .ephemeral).data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return "" }
        return String(decoding: data.prefix(4000), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
