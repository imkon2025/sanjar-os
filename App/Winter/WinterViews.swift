import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// A number from 0 to 1 that is the same every time for the same pair, so particles need no stored state.
private func noise(_ i: Int, _ k: Int) -> Double {
    let x = sin(Double(i) * 12.9898 + Double(k) * 78.233) * 43758.5453
    return x - x.rounded(.down)
}

private func wrap(_ value: Double) -> Double { value - value.rounded(.down) }

/// Draws one frame per tick and stops whenever nobody can see it.
private struct Frames: View {
    @ObservedObject private var winter = Winter.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    let draw: (inout GraphicsContext, CGSize, TimeInterval) -> Void

    var body: some View {
        let still = winter.frozen || reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still || scenePhase != .active)) { context in
            Canvas { canvas, size in
                draw(&canvas, size, still ? 100 : context.date.timeIntervalSinceReferenceDate)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private func flakes(_ canvas: inout GraphicsContext, _ size: CGSize, _ time: TimeInterval, count: Int, seed: Int,
                    radius: ClosedRange<Double>, speed: ClosedRange<Double>, wind: Double, color: Color, opacity: Double,
                    touches: [(point: CGPoint, date: Date)] = []) {
    for n in 0..<count {
        let i = n + seed
        let r = radius.lowerBound + noise(i, 1) * (radius.upperBound - radius.lowerBound)
        let v = speed.lowerBound + noise(i, 2) * (speed.upperBound - speed.lowerBound)
        let sway = sin(time * (0.4 + noise(i, 3)) + noise(i, 4) * 6) * 12
        var x = wrap(noise(i, 0) + time * wind / size.width) * (size.width + 24) - 12 + sway
        var y = wrap(noise(i, 5) + time * v / size.height) * (size.height + 24) - 12
        for touch in touches {
            let age = -touch.date.timeIntervalSinceNow
            let dx = x - touch.point.x, dy = y - touch.point.y
            let distance = max((dx * dx + dy * dy).squareRoot(), 1)
            guard age < 0.9, distance < 110 else { continue }
            let push = (1 - distance / 110) * 70 * sin(age / 0.9 * .pi)
            x += dx / distance * push
            y += dy / distance * push
        }
        canvas.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(color.opacity(opacity)))
    }
}

private func rain(_ canvas: inout GraphicsContext, _ size: CGSize, _ time: TimeInterval, count: Int, opacity: Double) {
    var path = Path()
    for i in 0..<count {
        let x = noise(i, 0) * size.width
        let y = wrap(noise(i, 5) + time * (520 + noise(i, 2) * 200) / size.height) * (size.height + 40) - 20
        path.move(to: CGPoint(x: x, y: y))
        path.addLine(to: CGPoint(x: x - 2, y: y + 14))
    }
    canvas.stroke(path, with: .color(Color(hex: 0x5C7FD6).opacity(opacity)), lineWidth: 1.2)
}

/// The background of every screen: sky colour and the far layer of weather.
struct WinterSky: View {
    @ObservedObject private var winter = Winter.shared

    var body: some View {
        let weather = winter.weather
        ZStack {
            LinearGradient(colors: top(weather), startPoint: .top, endPoint: .bottom)
            if winter.effects {
                Frames { canvas, size, time in
                    let soft = weather == .night ? Color.white : Color(hex: 0x8FAEF2)
                    switch weather {
                    case .rain:
                        rain(&canvas, size, time, count: 60, opacity: 0.28)
                    case .clear:
                        flakes(&canvas, size, time, count: 10, seed: 0, radius: 1.5...3, speed: 8...18, wind: 2, color: soft, opacity: 0.45)
                    default:
                        let heavy = weather == .heavy
                        flakes(&canvas, size, time, count: heavy ? 90 : 44, seed: 0, radius: 1...3, speed: 14...34, wind: heavy ? 18 : 3, color: soft, opacity: 0.6)
                        // Large blurred flakes give depth; one blur for the whole layer is cheap.
                        canvas.drawLayer { layer in
                            layer.addFilter(.blur(radius: 3))
                            flakes(&layer, size, time, count: heavy ? 14 : 8, seed: 500, radius: 5...9, speed: 24...44, wind: heavy ? 26 : 5, color: soft, opacity: 0.4)
                        }
                    }
                }
            }
        }
        .ignoresSafeArea()
    }

    private func top(_ weather: Weather) -> [Color] {
        let colors: [UInt32] = switch weather {
        case .snow: [0xDCEBFF, 0xF4F7FF, 0xF4F7FF]
        case .heavy: [0xCBDCFA, 0xEAF1FF, 0xF4F7FF]
        case .rain: [0xC9D6F0, 0xE8EEFB, 0xF4F7FF]
        case .night: [0xA9BCF0, 0xDCE4FB, 0xEEF2FF]
        case .clear: [0xD3EAFF, 0xF4F9FF, 0xFFFFFF]
        }
        return colors.map { Color(hex: $0) }
    }
}

/// In front of the interface: a few small flakes or drops, touch reactions and celebrations.
struct WinterFront: View {
    @ObservedObject private var winter = Winter.shared

    var body: some View {
        ZStack(alignment: .top) {
            if winter.effects {
                Frames { canvas, size, time in
                    let flake = Color(hex: 0x9CB9F7)
                    switch winter.weather {
                    case .rain:
                        // Drops running down the glass.
                        for i in 0..<5 {
                            let x = noise(i, 40) * size.width
                            let y = wrap(noise(i, 41) + time * (18 + noise(i, 42) * 30) / size.height) * size.height
                            var trail = Path()
                            trail.move(to: CGPoint(x: x, y: y - 46))
                            trail.addLine(to: CGPoint(x: x, y: y))
                            canvas.stroke(trail, with: .color(flake.opacity(0.28)), lineWidth: 2)
                            canvas.fill(Path(ellipseIn: CGRect(x: x - 3.5, y: y - 4, width: 7, height: 9)), with: .color(flake.opacity(0.55)))
                        }
                    case .clear:
                        break
                    default:
                        flakes(&canvas, size, time, count: winter.weather == .heavy ? 22 : 12, seed: 900, radius: 1.5...3.5, speed: 22...40,
                               wind: winter.weather == .heavy ? 22 : 4, color: flake, opacity: 0.55, touches: winter.touches)
                    }
                    for burst in winter.bursts where !winter.frozen {
                        draw(burst, in: &canvas, size: size)
                    }
                }
                .ignoresSafeArea()
            }
            if !winter.toast.isEmpty {
                Label(winter.toast, systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .padding(Theme.Space.l)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.top, Theme.Space.s)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .allowsHitTesting(false)
    }

    private func draw(_ burst: Burst, in canvas: inout GraphicsContext, size: CGSize) {
        let age = -burst.date.timeIntervalSinceNow
        guard age >= 0, age < burst.duration else { return }
        let fade = 1 - age / burst.duration
        let colors = [Color(hex: 0x315CEB), Color(hex: 0x7FA2F7), Color(hex: 0xF2C14A)]
        for i in 0..<(burst.point == nil ? 90 : 20) {
            let x: Double, y: Double
            if let point = burst.point {
                let angle = noise(i, 7) * .pi * 2, speed = 50 + noise(i, 8) * 110
                x = point.x + cos(angle) * speed * age
                y = point.y + sin(angle) * speed * age + 90 * age * age
            } else {
                x = noise(i, 9) * size.width + sin(age * 3 + noise(i, 10) * 6) * 16
                y = -40 - noise(i, 11) * size.height * 0.5 + age * (260 + noise(i, 12) * 200)
            }
            let r = 3 + noise(i, 13) * 5
            canvas.fill(star(CGPoint(x: x, y: y), r), with: .color(colors[i % 3].opacity(fade)))
        }
    }

    private func star(_ c: CGPoint, _ r: Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: c.x, y: c.y - r))
        for (x, y) in [(r, 0.0), (0.0, r), (-r, 0.0), (0.0, -r)] {
            path.addQuadCurve(to: CGPoint(x: c.x + x, y: c.y + y), control: c)
        }
        return path
    }
}

/// Snow lying along the top edge of a card. It stays within the card's padding and covers no content.
private struct CapShape: Shape {
    var depth: Double
    var animatableData: Double {
        get { depth }
        set { depth = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let seed = Int(rect.width + rect.height)
        let end = rect.width * (0.42 + noise(seed, 1) * 0.3)
        func drift(from start: Double, to stop: Double, height: Double) {
            path.move(to: CGPoint(x: start, y: 0))
            let step = (stop - start) / 4
            for i in 0..<4 {
                let x = start + Double(i) * step
                path.addQuadCurve(to: CGPoint(x: x + step, y: 0), control: CGPoint(x: x + step / 2, y: -height * (0.6 + noise(seed, i + 2) * 0.8)))
            }
            for i in (0..<4).reversed() {
                let x = start + Double(i) * step
                path.addQuadCurve(to: CGPoint(x: x, y: 0), control: CGPoint(x: x + step / 2, y: height * (0.5 + noise(seed, i + 8))))
            }
        }
        drift(from: 14, to: end, height: 6 * depth)
        drift(from: rect.width - 64, to: rect.width - 18, height: 4 * depth)
        return path
    }
}

private struct SnowCap: ViewModifier {
    @ObservedObject private var winter = Winter.shared
    @State private var settled = false

    private var depth: Double {
        guard winter.effects, winter.weather != .rain else { return 0 }
        return winter.drift ? 1.8 : winter.weather == .heavy ? 1.3 : 0.8
    }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                CapShape(depth: settled || winter.frozen ? depth : 0.1)
                    .fill(Color.white)
                    .shadow(color: Color(hex: 0x5C7FD6).opacity(0.28), radius: 2, y: 2)
                    .frame(height: 1)
                    .opacity(depth > 0 ? 1 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .topTrailing) {
                if winter.effects && winter.weather == .rain {
                    HStack(spacing: 7) {
                        ForEach([5.0, 3, 4], id: \.self) { size in
                            Circle()
                                .fill(LinearGradient(colors: [.white, Color(hex: 0x9CB9F7)], startPoint: .top, endPoint: .bottom))
                                .frame(width: size, height: size + 1)
                        }
                    }
                    .padding(Theme.Space.s)
                    .accessibilityHidden(true)
                }
            }
            .onAppear { withAnimation(.easeOut(duration: 3)) { settled = true } }
    }
}

extension View {
    func snowCap() -> some View { modifier(SnowCap()) }
}

/// The greeting after several days away. Wipe the snow with a finger or press the button.
struct SnowBlanket: View {
    @ObservedObject private var winter = Winter.shared
    @State private var wiped: [CGPoint] = []

    var body: some View {
        ZStack {
            Canvas { canvas, size in
                canvas.drawLayer { layer in
                    layer.fill(Path(CGRect(origin: .zero, size: size)),
                               with: .linearGradient(Gradient(colors: [.white, Color(hex: 0xDCEBFF)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                    flakes(&layer, size, 40, count: 140, seed: 2000, radius: 1.5...5, speed: 1...2, wind: 0, color: Color(hex: 0xAFC5FF), opacity: 0.6)
                    layer.blendMode = .destinationOut
                    layer.addFilter(.blur(radius: 12))
                    for point in wiped {
                        layer.fill(Path(ellipseIn: CGRect(x: point.x - 46, y: point.y - 46, width: 92, height: 92)), with: .color(.black))
                    }
                }
            }
            .ignoresSafeArea()
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    wiped.append(value.location)
                    if wiped.count > 110 { winter.clearBlanket() }
                })
            VStack(spacing: Theme.Space.l) {
                Image("Logo").resizable().scaledToFit().frame(width: 112, height: 112).accessibilityHidden(true)
                Text(L.t("Ты давно не заходил. Зима уже успела укрыть TARTIB снегом.",
                         "Шумо дер боз надаромадед. Зимистон TARTIB-ро бо барф пӯшонд."))
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.Palette.textPrimary)
                Text(L.t("Проведите пальцем по снегу", "Ангуштро аз болои барф гузаронед"))
                    .font(.subheadline).foregroundStyle(Theme.Palette.textSecondary)
                Button(L.t("Смахнуть снег", "Барфро тоза кардан")) { winter.clearBlanket() }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("clearSnow")
            }
            .tartibCard(padding: Theme.Space.xl)
            .padding(Theme.Space.xl)
        }
        .accessibilityAddTraits(.isModal)
    }
}

/// Reports where the screen was touched without taking the touch away from anything.
struct TouchSpy: UIViewRepresentable {
    final class Spy: UIView, UIGestureRecognizerDelegate {
        private var recognizer: UITapGestureRecognizer?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let window, recognizer == nil else { return }
            let tap = TouchDown()
            tap.cancelsTouchesInView = false
            tap.delaysTouchesEnded = false
            tap.delegate = self
            window.addGestureRecognizer(tap)
            recognizer = tap
        }

        func gestureRecognizer(_ first: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith second: UIGestureRecognizer) -> Bool { true }
    }

    private final class TouchDown: UITapGestureRecognizer {
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            super.touchesBegan(touches, with: event)
            if let point = touches.first?.location(in: nil) { Winter.shared.touch(point) }
            // Never claims the touch.
            state = .failed
        }
    }

    func makeUIView(context: Context) -> Spy {
        let view = Spy()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: Spy, context: Context) {}
}
