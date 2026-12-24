import GameCore
import SwiftUI

/// Every word of the game, in the app's two languages.
extension Hero {
    var name: String {
        switch self {
        case .somon: "Сомон"
        case .farid: "Фарид"
        case .alisher: "Алишер"
        case .madina: "Мадина"
        case .rahim: "Раҳим"
        case .daler: "Далер"
        }
    }

    var character: String {
        switch self {
        case .somon: L.t("Целеустремлённый: видит выгоду раньше других.", "Бомақсад: фоидаро пеш аз дигарон мебинад.")
        case .farid: L.t("Спокойный технарь: сначала разбирается, потом делает.", "Техники ором: аввал мефаҳмад, баъд мекунад.")
        case .alisher: L.t("Душа компании: договорится с кем угодно.", "Дили ҷамъомад: бо ҳар кас забон меёбад.")
        case .madina: L.t("Творческая: из простой идеи делает красивую.", "Эҷодкор: аз фикри оддӣ чизи зебо месозад.")
        case .rahim: L.t("Расчётливый: каждый доллар на счету.", "Ҳисобгар: ҳар доллар дар ҳисоб аст.")
        case .daler: L.t("Мечтатель с камерой: всегда ищет хороший кадр.", "Орзуманд бо камера: ҳамеша кадри хуб меҷӯяд.")
        }
    }
}

extension Mission.ID {
    var title: String {
        switch self {
        case .newStage: L.t("Новый этап", "Марҳилаи нав")
        case .firstMoney: L.t("Первые деньги", "Пулҳои аввал")
        }
    }

    var story: String {
        switch self {
        case .newStage: L.t("Утро в маленькой съёмной комнате. На телефоне сообщение: пора искать заработок.",
                            "Субҳ дар ҳуҷраи хурди иҷора. Дар телефон паём: вақти ҷустуҷӯи кор расид.")
        case .firstMoney: L.t("Хозяину кафе нужны листовки по всему району. Платит сорок долларов.",
                              "Соҳиби қаҳвахона мехоҳад варақаҳоро дар маҳалла паҳн кунанд. Чил доллар медиҳад.")
        }
    }

    /// One line per step, in the order of `Mission.steps`.
    var goals: [String] {
        switch self {
        case .newStage:
            [L.t("Прочитайте сообщение на телефоне", "Паёмро дар телефон хонед"),
             L.t("Выйдите из комнаты", "Аз ҳуҷра бароед"),
             L.t("Дойдите до кафе", "То қаҳвахона равед")]
        case .firstMoney:
            [L.t("Возьмите листовки в кафе", "Дар қаҳвахона варақаҳоро гиред"),
             L.t("Раздайте в парке", "Дар боғ паҳн кунед"),
             L.t("Раздайте у магазина", "Назди мағоза паҳн кунед"),
             L.t("Раздайте у банка", "Назди бонк паҳн кунед"),
             L.t("Вернитесь в кафе за оплатой", "Барои музд ба қаҳвахона баргардед")]
        }
    }
}

extension Spot {
    var name: String {
        switch self {
        case .bed: L.t("Кровать", "Кат")
        case .phone: L.t("Телефон", "Телефон")
        case .roomDoor: L.t("Дверь", "Дар")
        case .homeDoor: L.t("Дом", "Хона")
        case .cafe: L.t("Кафе", "Қаҳвахона")
        case .shop: L.t("Магазин", "Мағоза")
        case .park: L.t("Парк", "Боғ")
        case .bank: L.t("Банк", "Бонк")
        }
    }
}

extension Entry.Kind {
    var label: String {
        switch self {
        case .start: L.t("Стартовые деньги", "Пули оғоз")
        case .job: L.t("Заработок", "Музди кор")
        case .food: L.t("Еда", "Хӯрок")
        case .rent: L.t("Аренда комнаты", "Иҷораи ҳуҷра")
        }
    }
}

extension Outcome {
    var message: String {
        switch self {
        case .nothing, .enteredArea: ""
        case .stepDone: L.t("Шаг выполнен", "Қадам иҷро шуд")
        case .missionDone(let id, let money):
            L.t("Миссия «\(id.title)» выполнена", "Супориши «\(id.title)» иҷро шуд") + (money > 0 ? ", +$\(money)" : "")
        case .ate: L.t("Перекус, −$\(GameState.mealPrice)", "Хӯрок, −$\(GameState.mealPrice)")
        case .slept(let rent):
            L.t("Новое утро", "Субҳи нав") + (rent > 0 ? L.t(", аренда −$\(rent)", ", иҷора −$\(rent)") : "")
        case .notEnoughMoney: L.t("Не хватает денег", "Пул намерасад")
        case .tooTired: L.t("Слишком устали. Поешьте или поспите.", "Хеле монда шудед. Хӯрок хӯред ё хоб равед.")
        }
    }
}
