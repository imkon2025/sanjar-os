import GameCore
import SceneKit
import SwiftUI

/// Moves the character and the camera once a frame.
@MainActor
final class WorldDriver: NSObject, ObservableObject {
    let world: WorldScene
    private let session: GameSession
    var stick = CGVector.zero
    var running = false
    private var yaw = 0.0
    private var link: CADisplayLink?
    private var unsaved = 0.0
    private var cheered = 0

    init(session: GameSession, state: GameState) {
        self.session = session
        world = WorldScene(state: state)
        super.init()
        world.show(state)
        frame(0)
    }

    func start() {
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
        session.save()
    }

    func turn(by delta: Double) { yaw -= delta * 0.008 }

    @objc private func tick(_ link: CADisplayLink) {
        frame(min(link.targetTimestamp - link.timestamp, 0.05))
    }

    private func frame(_ seconds: Double) {
        guard let state = session.state else { return }
        let sx = Double(stick.dx), sy = Double(stick.dy)
        let strength = min(1, hypot(sx, sy))
        let sprint = running && state.canRun
        let speed = strength > 0.1 ? strength * (sprint ? 4.2 : 2.1) * (state.energy > 0 ? 1 : 0.5) : 0
        if speed > 0 && seconds > 0 {
            // The stick is relative to the camera: up is away from it.
            let x = (cos(yaw) * sx + sin(yaw) * sy) / strength
            let z = (-sin(yaw) * sx + cos(yaw) * sy) / strength
            let next = World.move(from: state.position, dx: x * speed * seconds, dz: z * speed * seconds, in: state.area)
            world.figure.eulerAngles.y = Float(atan2(x, z))
            session.move(to: next, seconds: seconds, running: sprint)
            unsaved += seconds
            if unsaved > 5 {
                unsaved = 0
                session.save()
            }
        }
        guard let now = session.state else { return }
        world.show(now)
        world.figure.position = SCNVector3(now.position.x, 0, now.position.z)
        if session.cheers != cheered {
            cheered = session.cheers
            world.figure.cheer()
        }
        world.figure.animate(seconds: seconds, speed: speed)
        let distance = now.area == .room ? 4.6 : 6.5
        let height = now.area == .room ? 3.4 : 3.6
        let goal = SCNVector3(now.position.x + sin(yaw) * distance, height, now.position.z + cos(yaw) * distance)
        world.camera.position = goal
        world.camera.look(at: SCNVector3(now.position.x, 0.9, now.position.z))
        world.fadeBuildings(from: GameCore.Point(now.position.x + sin(yaw) * distance, now.position.z + cos(yaw) * distance), to: now.position)
    }
}

private struct SceneHost: UIViewRepresentable {
    let world: WorldScene

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = world.scene
        view.pointOfView = world.camera
        view.antialiasingMode = .multisampling2X
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = true
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {}
}

private struct Joystick: View {
    let change: (CGVector) -> Void
    @State private var knob = CGSize.zero
    private let radius: CGFloat = 56

    var body: some View {
        ZStack {
            Circle().fill(.ultraThinMaterial)
            Circle().fill(.white).frame(width: 52, height: 52).shadow(radius: 3).offset(knob)
        }
        .frame(width: radius * 2, height: radius * 2)
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { value in
                let x = value.location.x - radius, y = value.location.y - radius
                let length = max(hypot(x, y), 1)
                let scale = min(length, radius) / length
                knob = CGSize(width: x * scale, height: y * scale)
                change(CGVector(dx: knob.width / radius, dy: knob.height / radius))
            }
            .onEnded { _ in
                knob = .zero
                change(.zero)
            })
        .accessibilityLabel(L.t("Движение", "Ҳаракат"))
        .accessibilityIdentifier("joystick")
    }
}

struct GameWorldView: View {
    @ObservedObject var session: GameSession
    @StateObject private var driver: WorldDriver
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var map = false
    @State private var reading = false
    @State private var running = false
    @State private var dragged: CGFloat = 0

    init(session: GameSession, state: GameState) {
        self.session = session
        _driver = StateObject(wrappedValue: WorldDriver(session: session, state: state))
    }

    var body: some View {
        ZStack {
            SceneHost(world: driver.world)
                .ignoresSafeArea()
                .gesture(DragGesture()
                    .onChanged { value in
                        driver.turn(by: value.translation.width - dragged)
                        dragged = value.translation.width
                    }
                    .onEnded { _ in dragged = 0 })
            if let state = session.shown { hud(state) }
        }
        .onAppear { driver.start() }
        .onDisappear { driver.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { driver.start() } else { driver.stop() }
        }
        .sheet(isPresented: $map) { GameMapView(session: session) }
        .alert(L.t("Новое сообщение", "Паёми нав"), isPresented: $reading) {
            Button("OK") {}
        } message: {
            Text(L.t("«Привет! В кафе у дороги ищут помощника. Загляни, это шанс заработать».",
                     "«Салом! Дар қаҳвахонаи назди роҳ ёрдамчӣ меҷӯянд. Биё, имконияти пул кор кардан аст»."))
        }
    }

    private func hud(_ state: GameState) -> some View {
        VStack(spacing: Theme.Space.s) {
            HStack(spacing: Theme.Space.m) {
                Button { dismiss() } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44).background(.ultraThinMaterial, in: Circle()) }
                    .accessibilityLabel(L.t("В меню", "Ба меню"))
                    .accessibilityIdentifier("leaveWorld")
                VStack(alignment: .leading, spacing: 2) {
                    Text("$\(state.money)").font(.title3.weight(.bold)).monospacedDigit().accessibilityIdentifier("gameMoney")
                    Text(L.t("День \(state.day), ", "Рӯзи \(state.day), ") + String(format: "%02d:%02d", state.minute / 60, state.minute % 60))
                        .font(.caption).monospacedDigit()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: Theme.Space.xs) {
                    Label("\(Int(state.energy))", systemImage: "bolt.fill").font(.caption.weight(.semibold)).monospacedDigit()
                    TartibProgressBar(value: state.energy / 100, color: Theme.Palette.success).frame(width: 96)
                }
                Button { map = true } label: { Image(systemName: "map.fill").frame(width: 44, height: 44).background(.ultraThinMaterial, in: Circle()) }
                    .accessibilityLabel(L.t("Карта", "Харита"))
            }
            .padding(Theme.Space.m)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Theme.Radius.card))

            if let mission = state.mission {
                VStack(alignment: .leading, spacing: 2) {
                    Text(mission.title).font(.caption).foregroundStyle(Theme.Palette.textSecondary)
                    Text(mission.goals[state.step]).font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Space.m)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                .accessibilityIdentifier("goal")
            }
            if !session.message.isEmpty {
                Text(session.message).font(.subheadline.weight(.semibold)).padding(Theme.Space.m)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            Spacer()
            HStack(alignment: .bottom) {
                Joystick { driver.stick = $0 }
                Spacer()
                VStack(spacing: Theme.Space.m) {
                    if let spot = session.nearby {
                        Button {
                            let message = state.target == .phone && spot == .phone
                            session.use()
                            if message { reading = true }
                        } label: {
                            Label(spot.name, systemImage: "hand.tap.fill").font(.headline).padding(.horizontal, Theme.Space.l).frame(height: 56)
                                .foregroundStyle(.white).background(Theme.hero, in: Capsule())
                        }
                        .accessibilityIdentifier("interact")
                    }
                    Button {
                        running.toggle()
                        driver.running = running
                    } label: {
                        Image(systemName: "figure.run").font(.title2).frame(width: 64, height: 64)
                            .foregroundStyle(running ? .white : Theme.Palette.accent)
                            .background(running ? AnyShapeStyle(Theme.hero) : AnyShapeStyle(.ultraThinMaterial), in: Circle())
                    }
                    .accessibilityLabel(L.t("Бег", "Давидан"))
                }
            }
        }
        .foregroundStyle(Theme.Palette.textPrimary)
        .padding(Theme.Space.l)
    }
}

/// The area from above: buildings, places and where you stand.
struct GameMapView: View {
    @ObservedObject var session: GameSession

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                Text(L.t("Карта", "Харита")).font(.title2.weight(.bold))
                if let state = session.state {
                    let half = World.halfSize(state.area)
                    GeometryReader { proxy in
                        let scale = proxy.size.width / (half * 2)
                        ZStack {
                            RoundedRectangle(cornerRadius: Theme.Radius.card).fill(Theme.Palette.lightBlue)
                            ForEach(World.blocks(state.area), id: \.name) { block in
                                RoundedRectangle(cornerRadius: 4).fill(Theme.Palette.softBlue)
                                    .frame(width: block.width * scale, height: block.depth * scale)
                                    .position(x: (block.center.x + half) * scale, y: (block.center.z + half) * scale)
                            }
                            ForEach(Spot.allCases.filter { $0.area == state.area }, id: \.self) { spot in
                                VStack(spacing: 0) {
                                    Image(systemName: spot == state.target ? "star.circle.fill" : "mappin.circle.fill")
                                        .foregroundStyle(spot == state.target ? Theme.Palette.warning : Theme.Palette.accent)
                                    Text(spot.name).font(.caption2)
                                }
                                .position(x: (spot.point.x + half) * scale, y: (spot.point.z + half) * scale)
                            }
                            Circle().fill(Theme.Palette.danger).frame(width: 14, height: 14)
                                .position(x: (state.position.x + half) * scale, y: (state.position.z + half) * scale)
                        }
                    }
                    .aspectRatio(1, contentMode: .fit)
                    Text(L.t("Красная точка: вы. Звезда: цель.", "Нуқтаи сурх: шумо. Ситора: ҳадаф."))
                        .font(.footnote).foregroundStyle(Theme.Palette.textSecondary)
                }
            }
            .foregroundStyle(Theme.Palette.textPrimary)
            .padding(Theme.Space.xl)
        }
        .tartibSheet()
    }
}
