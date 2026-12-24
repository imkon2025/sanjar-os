import GameCore
import SwiftUI

/// The running game: owns the state and writes it to disk.
@MainActor
final class GameSession: ObservableObject {
    let store: SaveStore
    /// Grows with every finished mission; the character claps.
    private(set) var cheers = 0
    /// The live state. Moving around changes it every frame, so it is not published.
    private(set) var state: GameState?
    /// What the screen shows; updated only when something visible changes.
    @Published private(set) var shown: GameState?
    @Published private(set) var nearby: Spot?
    @Published var message = ""
    @Published var problem = ""

    init(directory: URL) {
        store = SaveStore(directory: directory)
        state = store.load()
        shown = state
        if state == nil && store.exists {
            problem = L.t("Сохранение повреждено и не открылось. Можно начать новую игру.",
                          "Сабти бозӣ вайрон шудааст ва кушода нашуд. Бозии нав оғоз кардан мумкин аст.")
        }
    }

    func start(_ hero: Hero) {
        state = GameState(hero: hero)
        nearby = nil
        save()
        refresh()
    }

    func move(to point: GameCore.Point, seconds: Double, running: Bool) {
        state?.position = point
        state?.walk(seconds: seconds, running: running)
        guard let state else { return }
        let spot = World.nearestSpot(to: state.position, in: state.area)
        if spot != nearby { nearby = spot }
        if state.minute != shown?.minute { refresh() }
    }

    func use() {
        guard let spot = nearby else { return }
        guard let outcome = state?.use(spot) else { return }
        Haptic.tap()
        if case .missionDone = outcome {
            Haptic.success()
            cheers += 1
        }
        message = outcome.message
        nearby = state.flatMap { World.nearestSpot(to: $0.position, in: $0.area) }
        refresh()
        save()
        let text = message
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            if message == text { message = "" }
        }
    }

    func refresh() { shown = state }

    func save() {
        guard let state else { return }
        do { try store.save(state) } catch {
            problem = L.t("Не удалось сохранить игру: ", "Бозӣ сабт нашуд: ") + error.localizedDescription
        }
    }
}
