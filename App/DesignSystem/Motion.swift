import SwiftUI

/// Everything that moves under the finger or on its own lives here.
enum Motion {
    static let bounce = Animation.spring(response: 0.32, dampingFraction: 0.5)
    /// UI tests must see the app come to rest.
    @MainActor static var endless: Bool { !Winter.shared.frozen }
}

/// Cards, tiles and icon buttons give way under the finger and spring back.
struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.93 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(Motion.bounce, value: configuration.isPressed)
    }
}

/// The same spring for buttons that are just coloured text.
struct LinkStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.Palette.accentText)
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.93 : 1)
            .opacity(!isEnabled ? 0.35 : configuration.isPressed ? 0.7 : 1)
            .animation(Motion.bounce, value: configuration.isPressed)
    }
}

/// A 3D illustration: it pops in, floats a little, and can be poked.
struct Sticker: View {
    let name: String
    let height: CGFloat
    /// Off inside a button, so the tap reaches the button.
    var pokes = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var poked = 0

    var body: some View {
        let still = reduceMotion || !Motion.endless
        Image(name).resizable().scaledToFit().frame(height: height)
            .phaseAnimator(still ? [false] : [false, true]) { view, up in
                view.offset(y: up ? -4 : 3).rotationEffect(.degrees(up ? 2 : -2))
            } animation: { _ in
                .easeInOut(duration: 1.8)
            }
            .keyframeAnimator(initialValue: 0.0, trigger: poked) { view, angle in
                view.rotationEffect(.degrees(angle)).scaleEffect(1 + abs(angle) / 120)
            } keyframes: { _ in
                KeyframeTrack {
                    SpringKeyframe(16, duration: 0.14)
                    SpringKeyframe(-12, duration: 0.14)
                    SpringKeyframe(6, duration: 0.12)
                    SpringKeyframe(0, duration: 0.2)
                }
            }
            .scaleEffect(shown || still ? 1 : 0.4)
            .opacity(shown || still ? 1 : 0)
            .onAppear { withAnimation(.spring(response: 0.55, dampingFraction: 0.6)) { shown = true } }
            .modifier(Poke(active: pokes && !reduceMotion) {
                Haptic.tap()
                poked += 1
            })
            .accessibilityHidden(true)
    }
}

private struct Poke: ViewModifier {
    let active: Bool
    let action: () -> Void

    @ViewBuilder func body(content: Content) -> some View {
        if active { content.onTapGesture(perform: action) } else { content }
    }
}
