import GameCore
import SceneKit
import SwiftUI

/// Opens the game over the whole screen. Its saves live in their own folder.
struct BusinessLifeView: View {
    @StateObject private var session: GameSession
    @Environment(\.dismiss) private var dismiss
    @State private var playing = false
    @State private var choosing = false
    @State private var confirmNew = false

    init(directory: URL) {
        _session = StateObject(wrappedValue: GameSession(directory: directory))
    }

    var body: some View {
        NavigationStack {
            TartibScreen(title: "Business Life") {
                if !session.problem.isEmpty { Text(session.problem).foregroundStyle(Theme.Palette.dangerText).tartibCard() }
                if let state = session.shown {
                    VStack(alignment: .leading, spacing: Theme.Space.m) {
                        HStack {
                            HeroPreview(hero: state.hero).frame(width: 96, height: 128)
                            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                                Text(state.hero.name).font(.title2.weight(.bold))
                                Text(L.t("День \(state.day), уровень \(state.level), $\(state.money)", "Рӯзи \(state.day), дараҷаи \(state.level), $\(state.money)"))
                                    .font(.subheadline).foregroundStyle(Theme.Palette.textSecondary)
                            }
                        }
                        Button(L.t("Продолжить игру", "Давом додани бозӣ")) { playing = true }
                            .buttonStyle(PrimaryButtonStyle())
                            .accessibilityIdentifier("continueGame")
                    }
                    .tartibCard()
                }
                Button {
                    if session.state == nil { choosing = true } else { confirmNew = true }
                } label: {
                    row(L.t("Новая игра", "Бозии нав"), "plus.circle.fill")
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("newGame")

                if session.shown != nil {
                    NavigationLink { CharacterScreen(session: session) } label: { row(L.t("Персонаж", "Қаҳрамон"), "person.fill") }
                        .buttonStyle(PressStyle()).accessibilityIdentifier("gameCharacter")
                    NavigationLink { MissionsScreen(session: session) } label: { row(L.t("Миссии", "Супоришҳо"), "flag.fill") }
                        .buttonStyle(PressStyle()).accessibilityIdentifier("gameMissions")
                    NavigationLink { InventoryScreen(session: session) } label: { row(L.t("Инвентарь и деньги", "Ашё ва пул"), "bag.fill") }
                        .buttonStyle(PressStyle()).accessibilityIdentifier("gameInventory")
                }
                Text(L.t("Прототип, первый этап. Игровые деньги и задания не связаны с вашими настоящими финансами и задачами.",
                         "Намунаи аввал, марҳилаи якум. Пул ва супоришҳои бозӣ ба молия ва вазифаҳои ҳақиқии шумо алоқа надоранд."))
                    .font(.footnote).foregroundStyle(Theme.Palette.textSecondary)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L.t("Выйти", "Баромадан")) { dismiss() }.accessibilityIdentifier("closeGame")
                }
            }
        }
        .fullScreenCover(isPresented: $choosing) {
            CharacterSelectView { hero in
                session.start(hero)
                choosing = false
                playing = true
            }
        }
        .fullScreenCover(isPresented: $playing, onDismiss: { session.refresh() }) {
            if let state = session.state { GameWorldView(session: session, state: state) }
        }
        .confirmationDialog(L.t("Текущий прогресс будет заменён новой игрой.", "Пешрафти ҳозира бо бозии нав иваз мешавад."),
                            isPresented: $confirmNew, titleVisibility: .visible) {
            Button(L.t("Начать заново", "Аз нав оғоз кардан"), role: .destructive) { choosing = true }
        }
    }

    private func row(_ title: String, _ symbol: String) -> some View {
        HStack(spacing: Theme.Space.m) {
            TartibIcon(symbol: symbol)
            Text(title).font(.body.weight(.medium)).foregroundStyle(Theme.Palette.textPrimary)
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Theme.Palette.softBlue)
        }
        .tartibCard()
    }
}

/// A turning 3D character.
struct HeroPreview: UIViewRepresentable {
    let hero: Hero

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.autoenablesDefaultLighting = true
        view.antialiasingMode = .multisampling4X
        view.isUserInteractionEnabled = false
        fill(view)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        if view.scene?.rootNode.childNode(withName: hero.rawValue, recursively: false) == nil { fill(view) }
    }

    private func fill(_ view: SCNView) {
        let scene = SCNScene()
        let figure = Figure(hero)
        figure.name = hero.rawValue
        if !UIAccessibility.isReduceMotionEnabled {
            figure.runAction(.repeatForever(.customAction(duration: 60) { node, elapsed in
                (node as? Figure)?.show("Idle", at: Float(elapsed))
            }))
        }
        scene.rootNode.addChildNode(figure)
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 34
        camera.position = SCNVector3(0, 0.85, 3.2)
        scene.rootNode.addChildNode(camera)
        view.scene = scene
        view.pointOfView = camera
    }
}

struct CharacterSelectView: View {
    let choose: (Hero) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var hero = Hero.somon

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            HStack {
                Button(L.t("Назад", "Бозгашт")) { dismiss() }
                Spacer()
                Text(L.t("Кто вы?", "Шумо кистед?")).font(.headline)
                Spacer()
                Button(L.t("Назад", "Бозгашт")) {}.hidden()
            }
            HeroPreview(hero: hero).frame(maxHeight: .infinity)
            VStack(spacing: Theme.Space.s) {
                Text(hero.name).font(.title.weight(.bold))
                Text(hero.character).font(.subheadline).foregroundStyle(Theme.Palette.textSecondary).multilineTextAlignment(.center)
                SkillBars(skills: hero.skills)
            }
            .tartibCard()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: Theme.Space.s) {
                ForEach(Hero.allCases, id: \.self) { item in
                    Button(item.name) {
                        Haptic.tap()
                        hero = item
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(item == hero ? .white : Theme.Palette.textPrimary)
                    .background(item == hero ? Theme.Palette.accent : Theme.Palette.card, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                    .accessibilityIdentifier("hero-\(item.rawValue)")
                }
            }
            Button(L.t("Начать за персонажа \(hero.name)", "Бо \(hero.name) оғоз кардан")) { choose(hero) }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("confirmHero")
        }
        .foregroundStyle(Theme.Palette.textPrimary)
        .padding(Theme.Space.l)
        .background(Theme.Palette.background.ignoresSafeArea())
    }
}

private struct SkillBars: View {
    let skills: Skills

    var body: some View {
        VStack(spacing: Theme.Space.xs) {
            bar(L.t("Бизнес", "Тиҷорат"), skills.business)
            bar(L.t("Творчество", "Эҷодкорӣ"), skills.creativity)
            bar(L.t("Общение", "Муошират"), skills.communication)
            bar(L.t("Техника", "Техника"), skills.tech)
        }
    }

    private func bar(_ title: String, _ value: Int) -> some View {
        HStack {
            Text(title).font(.caption).frame(width: 96, alignment: .leading)
            TartibProgressBar(value: Double(value) / 5)
        }
    }
}

private struct CharacterScreen: View {
    @ObservedObject var session: GameSession

    var body: some View {
        TartibScreen(title: L.t("Персонаж", "Қаҳрамон")) {
            if let state = session.shown {
                HeroPreview(hero: state.hero).frame(height: 240)
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    Text(state.hero.name).font(.title2.weight(.bold))
                    InfoRow(title: L.t("Энергия", "Қувва"), value: "\(Int(state.energy))")
                    InfoRow(title: L.t("Здоровье", "Саломатӣ"), value: "\(Int(state.health))")
                    InfoRow(title: L.t("Настроение", "Кайфият"), value: "\(Int(state.mood))")
                    InfoRow(title: L.t("Репутация", "Обрӯ"), value: "\(state.reputation)")
                    InfoRow(title: L.t("Опыт", "Таҷриба"), value: "\(state.experience)")
                    SkillBars(skills: state.skills)
                }
                .tartibCard()
            }
        }
    }
}

private struct MissionsScreen: View {
    @ObservedObject var session: GameSession

    var body: some View {
        TartibScreen(title: L.t("Миссии", "Супоришҳо")) {
            if let state = session.shown {
                ForEach(Mission.ID.allCases, id: \.self) { id in
                    let mission = Mission.with(id)
                    let done = state.completed.contains(id)
                    let current = state.mission == id
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        HStack {
                            Text(id.title).font(.headline)
                            Spacer()
                            Text(done ? L.t("Выполнена", "Иҷро шуд") : current ? L.t("Идёт", "Ҷорӣ") : L.t("Закрыта", "Баста"))
                                .font(.caption.weight(.semibold)).foregroundStyle(done ? Theme.Palette.successText : Theme.Palette.textSecondary)
                        }
                        if done || current {
                            Text(id.story).font(.subheadline)
                            ForEach(Array(id.goals.enumerated()), id: \.offset) { index, goal in
                                Label(goal, systemImage: done || (current && index < state.step) ? "checkmark.circle.fill" : "circle")
                                    .font(.subheadline)
                            }
                            TartibProgressBar(value: done ? 1 : current ? Double(state.step) / Double(mission.steps.count) : 0)
                        }
                        Text(L.t("Награда: ", "Мукофот: ") + (mission.money > 0 ? "$\(mission.money), " : "") + "\(mission.experience) XP")
                            .font(.caption).foregroundStyle(Theme.Palette.textSecondary)
                    }
                    .tartibCard()
                }
                if state.mission == nil {
                    EmptyRow(text: L.t("Все миссии этого этапа пройдены. Следующие: первый клиент и своё агентство.",
                                       "Ҳамаи супоришҳои ин марҳила иҷро шуданд. Оянда: муштарии аввал ва агентии худ."))
                }
            }
        }
    }
}

private struct InventoryScreen: View {
    @ObservedObject var session: GameSession

    var body: some View {
        TartibScreen(title: L.t("Инвентарь", "Ашё")) {
            if let state = session.shown {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    InfoRow(title: L.t("Смартфон", "Смартфон"), subtitle: L.t("Базовый", "Оддӣ"))
                    InfoRow(title: L.t("Комната", "Ҳуҷра"), subtitle: L.t("Аренда $\(GameState.weeklyRent) в неделю", "Иҷора $\(GameState.weeklyRent) дар ҳафта"))
                }
                .tartibCard()
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    TartibHeader(title: L.t("Игровые деньги: $\(state.money)", "Пули бозӣ: $\(state.money)"))
                    InfoRow(title: L.t("Выручка", "Даромад"), value: "$\(state.revenue)")
                    InfoRow(title: L.t("Расходы", "Хароҷот"), value: "$\(state.expenses)")
                    InfoRow(title: L.t("Чистая прибыль", "Фоидаи соф"), value: "$\(state.profit)")
                }
                .tartibCard()
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(Array(state.ledger.enumerated().reversed()), id: \.offset) { _, entry in
                        InfoRow(title: entry.kind.label, subtitle: L.t("День \(entry.day)", "Рӯзи \(entry.day)"),
                                value: (entry.amount > 0 ? "+$\(entry.amount)" : "−$\(-entry.amount)"),
                                valueColor: entry.amount > 0 ? Theme.Palette.successText : Theme.Palette.dangerText)
                    }
                }
                .tartibCard()
            }
        }
    }
}
