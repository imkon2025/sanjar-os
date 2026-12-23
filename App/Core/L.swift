import Foundation
import TartibData

/// Every interface string is written as a pair, so a missing translation does not compile.
enum L {
    static let appName = "TARTIB"
    static let slogan = "Ҳама чиз дар ҷояш"

    static var language: String { UserDefaults.standard.string(forKey: "language") ?? "tg" }
    static var locale: Locale { Locale(identifier: language == "ru" ? "ru_RU" : "tg_TJ") }
    static func t(_ ru: String, _ tg: String) -> String { language == "ru" ? ru : tg }

    static func date(_ date: Date, time: Bool = false) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: time ? .shortened : .omitted).locale(locale))
    }
    static func money(_ minor: Int, _ currency: Currency) -> String { "\(Amount.text(minor)) \(currency.rawValue)" }
}

protocol Labeled: CaseIterable, Hashable { var label: String { get } }

extension Priority: Labeled {
    var label: String {
        switch self {
        case .low: L.t("Низкий", "Паст")
        case .medium: L.t("Средний", "Миёна")
        case .high: L.t("Высокий", "Баланд")
        case .urgent: L.t("Срочный", "Таъҷилӣ")
        }
    }
}
extension TaskStatus: Labeled {
    var label: String {
        switch self {
        case .inbox: L.t("Входящие", "Воридотӣ")
        case .planned: L.t("Запланирована", "Ба нақша гирифта")
        case .inProgress: L.t("В работе", "Дар иҷро")
        case .completed: L.t("Выполнена", "Иҷро шуд")
        case .cancelled: L.t("Отменена", "Бекор шуд")
        }
    }
}
extension ProjectStatus: Labeled {
    var label: String {
        switch self {
        case .planning: L.t("Планирование", "Банақшагирӣ")
        case .active: L.t("Активный", "Фаъол")
        case .onHold: L.t("Приостановлен", "Боздошта")
        case .completed: L.t("Завершён", "Анҷомёфта")
        case .archived: L.t("В архиве", "Дар бойгонӣ")
        }
    }
}
extension ClientStatus: Labeled {
    var label: String {
        switch self {
        case .lead: L.t("Потенциальный", "Эҳтимолӣ")
        case .active: L.t("Активный", "Фаъол")
        case .inactive: L.t("Неактивный", "Ғайрифаъол")
        }
    }
}
extension InteractionKind: Labeled {
    var label: String {
        switch self {
        case .note: L.t("Заметка", "Ёддошт")
        case .meeting: L.t("Встреча", "Вохӯрӣ")
        case .message: L.t("Сообщение", "Паём")
        case .contract: L.t("Договор", "Шартнома")
        case .service: L.t("Услуга", "Хизматрасонӣ")
        }
    }
}
extension ContentType: Labeled {
    var label: String {
        switch self {
        case .reel: "Reels"
        case .story: "Stories"
        case .post: L.t("Пост", "Пост")
        case .carousel: L.t("Карусель", "Карусел")
        case .video: L.t("Видео YouTube", "Видеои YouTube")
        case .short: "Shorts"
        }
    }
}
extension ContentStatus: Labeled {
    var label: String {
        switch self {
        case .idea: L.t("Идея", "Идея")
        case .script: L.t("Сценарий", "Сенария")
        case .readyToFilm: L.t("Готов к съёмке", "Омодаи наворбардорӣ")
        case .filming: L.t("Съёмка", "Наворбардорӣ")
        case .editing: L.t("Монтаж", "Монтаж")
        case .review: L.t("Проверка", "Санҷиш")
        case .scheduled: L.t("Запланирован", "Ба нақша гирифта")
        case .published: L.t("Опубликован", "Нашр шуд")
        }
    }
}
extension IdeaCategory: Labeled {
    var label: String {
        switch self {
        case .business: L.t("Бизнес", "Бизнес")
        case .content: L.t("Контент", "Контент")
        case .marketing: L.t("Маркетинг", "Маркетинг")
        case .personal: L.t("Личное", "Шахсӣ")
        case .product: L.t("Продукт", "Маҳсулот")
        case .technology: L.t("Технологии", "Технология")
        case .other: L.t("Другое", "Дигар")
        }
    }
}
extension IdeaStatus: Labeled {
    var label: String {
        switch self {
        case .new: L.t("Новая", "Нав")
        case .analyzing: L.t("Изучается", "Таҳлил мешавад")
        case .approved: L.t("Одобрена", "Тасдиқ шуд")
        case .inProgress: L.t("В работе", "Дар иҷро")
        case .implemented: L.t("Реализована", "Амалӣ шуд")
        case .archived: L.t("В архиве", "Дар бойгонӣ")
        }
    }
}
extension MoneyKind: Labeled {
    var label: String {
        switch self {
        case .income: L.t("Доход", "Даромад")
        case .advance: L.t("Аванс полученный", "Аванси гирифташуда")
        case .expense: L.t("Расход", "Хароҷот")
        case .payment: L.t("Выплата", "Пардохт")
        case .refund: L.t("Возврат клиенту", "Баргардондан ба муштарӣ")
        case .debtToMe: L.t("Мне должны", "Ба ман қарздоранд")
        case .debtByMe: L.t("Я должен", "Ман қарздорам")
        }
    }
}
extension Currency: Labeled { var label: String { rawValue } }
extension MoneyCategory: Labeled {
    var label: String {
        switch self {
        case .client: L.t("Оплата клиента", "Пардохти муштарӣ")
        case .editing: L.t("Монтаж", "Монтаж")
        case .filming: L.t("Съёмка", "Наворбардорӣ")
        case .equipment: L.t("Техника", "Таҷҳизот")
        case .transport: L.t("Транспорт", "Нақлиёт")
        case .food: L.t("Еда", "Хӯрок")
        case .subscription: L.t("Подписки", "Обуна")
        case .personal: L.t("Личное", "Шахсӣ")
        case .other: L.t("Другое", "Дигар")
        }
    }
}
extension EventKind: Labeled {
    var label: String {
        switch self {
        case .meeting: L.t("Встреча", "Вохӯрӣ")
        case .deadline: L.t("Дедлайн", "Мӯҳлат")
        case .filming: L.t("Съёмка", "Наворбардорӣ")
        case .editing: L.t("Монтаж", "Монтаж")
        case .personal: L.t("Личное", "Шахсӣ")
        case .reminder: L.t("Напоминание", "Ёдраскунӣ")
        }
    }
}
