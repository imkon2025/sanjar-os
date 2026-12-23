import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// A language model that runs on the iPhone. Nothing is ever sent over the network.
protocol LocalAIService {
    /// nil when the model can be used, otherwise why it cannot.
    var unavailableReason: String? { get }
    func answer(_ question: String, context: String) async throws -> String
}

struct UnavailableAI: LocalAIService {
    let unavailableReason: String?
    func answer(_ question: String, context: String) async throws -> String { throw CocoaError(.featureUnsupported) }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
struct AppleModelAI: LocalAIService {
    var unavailableReason: String? {
        let model = SystemLanguageModel.default
        guard case .available = model.availability else {
            return L.t("Локальная модель Apple недоступна на этом iPhone или не включена.",
                       "Модели маҳаллии Apple дар ин iPhone дастрас нест ё фаъол нашудааст.")
        }
        guard model.supportsLocale(L.locale) else {
            return L.t("Локальная модель Apple пока не поддерживает русский язык интерфейса.",
                       "Модели маҳаллии Apple забони тоҷикиро ҳоло дастгирӣ намекунад.")
        }
        return nil
    }

    func answer(_ question: String, context: String) async throws -> String {
        let session = LanguageModelSession(instructions: L.t(
            "Ты помощник по личным делам. Отвечай кратко и только по данным из контекста. Если данных нет, скажи об этом.",
            "Ту ёрдамчии корҳои шахсӣ ҳастӣ. Кӯтоҳ ва танҳо аз рӯйи маълумоти контекст ҷавоб деҳ. Агар маълумот набошад, инро бигӯ."))
        return try await session.respond(to: "\(context)\n\n\(question)").content
    }
}
#endif

enum LocalAI {
    static func current() -> LocalAIService {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return AppleModelAI() }
        #endif
        return UnavailableAI(unavailableReason: L.t("Для локальной модели Apple нужна iOS 26 или новее.",
                                                    "Барои модели маҳаллии Apple iOS 26 ё навтар лозим аст."))
    }
}
