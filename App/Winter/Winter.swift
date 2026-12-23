import SwiftUI

enum Weather: String, CaseIterable {
    case snow, heavy, rain, night, clear

    var label: String {
        switch self {
        case .snow: L.t("Снегопад", "Барфборӣ")
        case .heavy: L.t("Сильный снег", "Барфи сахт")
        case .rain: L.t("Дождь", "Борон")
        case .night: L.t("Зимняя ночь", "Шаби зимистон")
        case .clear: L.t("Ясная зима", "Зимистони соф")
        }
    }

    /// The local scenario: no weather service, only the clock, the date and how long the app was away.
    static func automatic(_ now: Date, absentDays: Int, calendar: Calendar = .current) -> Weather {
        if absentDays >= 3 { return .heavy }
        let hour = calendar.component(.hour, from: now)
        if hour >= 21 || hour < 6 { return .night }
        let days: [Weather] = [.snow, .snow, .clear, .heavy, .snow, .rain, .clear]
        return days[(calendar.ordinality(of: .day, in: .era, for: now) ?? 0) % days.count]
    }
}

struct Burst {
    let point: CGPoint?
    let date: Date
    var duration: TimeInterval { point == nil ? 2.8 : 1.2 }
}

/// The state of the winter world. Nothing here touches the user's records.
@MainActor
final class Winter: ObservableObject {
    static let shared = Winter()
    static let absenceDays = 3

    @Published private(set) var weather = Weather.snow
    /// Full screen of snow after a long absence, until the user wipes it away.
    @Published var blanket = false
    /// Extra snow lying on the cards, after an absence.
    @Published private(set) var drift = false
    @Published private(set) var bursts: [Burst] = []
    @Published private(set) var toast = ""
    /// Read by the particle layer each frame, so they are not published.
    private(set) var touches: [(point: CGPoint, date: Date)] = []

    /// UI tests draw one still frame: endless animation would keep them waiting.
    let frozen: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-uitest")
        #else
        return false
        #endif
    }()

    var effects: Bool { UserDefaults.standard.object(forKey: "winterEffects") as? Bool ?? true }

    /// Called every time the app comes to the front.
    func appeared(now: Date = Date()) {
        let defaults = UserDefaults.standard
        var last = defaults.double(forKey: "lastOpen")
        var days = last > 0 ? Int((now.timeIntervalSince1970 - last) / 86_400) : 0
        #if DEBUG
        if frozen { days = Int(ProcessInfo.processInfo.environment["absent"] ?? "") ?? 0 }
        #endif
        last = now.timeIntervalSince1970
        defaults.set(last, forKey: "lastOpen")
        if days >= Self.absenceDays && effects {
            blanket = true
            drift = true
        }
        refresh(now: now, absentDays: days)
    }

    func refresh(now: Date = Date(), absentDays: Int = 0) {
        let chosen = Weather(rawValue: UserDefaults.standard.string(forKey: "winterWeather") ?? "")
        let next = chosen ?? Weather.automatic(now, absentDays: absentDays)
        withAnimation(.easeInOut(duration: 1.2)) { weather = next }
        objectWillChange.send()
    }

    func clearBlanket() {
        Haptic.tap()
        withAnimation(.easeOut(duration: 0.6)) { blanket = false }
        // The snow on the cards melts a little later.
        Task {
            try? await Task.sleep(for: .seconds(8))
            withAnimation(.easeInOut(duration: 2)) { drift = false }
        }
    }

    func touch(_ point: CGPoint) {
        touches = Array(touches.filter { -$0.date.timeIntervalSinceNow < 1 }.suffix(3)) + [(point: point, date: Date())]
    }

    /// A small burst where the finger was, or a snowfall over the whole screen when the day is finished.
    func celebrate(dayFinished: Bool = false) {
        guard effects else { return }
        let burst = Burst(point: dayFinished ? nil : touches.last?.point ?? CGPoint(x: 200, y: 300), date: Date())
        if !UIAccessibility.isReduceMotionEnabled { bursts.append(burst) }
        if dayFinished { withAnimation { toast = L.t("Все дела на сегодня сделаны", "Ҳамаи корҳои имрӯз анҷом шуд") } }
        Task {
            try? await Task.sleep(for: .seconds(burst.duration))
            bursts.removeAll { $0.date == burst.date }
            if dayFinished { withAnimation { toast = "" } }
        }
    }
}
