import Foundation

/// In-app language, independent of the iPhone language.
enum AppLanguage: String, CaseIterable, Identifiable {
    case tg, ru

    var id: String { rawValue }
    var nativeName: String { self == .tg ? "Тоҷикӣ" : "Русский" }
    var locale: Locale { Locale(identifier: self == .tg ? "tg_TJ" : "ru_RU") }

    func string(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: nil, table: nil)
    }

    func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: string(key), locale: locale, arguments: arguments)
    }

    private var bundle: Bundle {
        Bundle.main.path(forResource: rawValue, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }
}
