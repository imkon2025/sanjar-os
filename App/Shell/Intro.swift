import SwiftUI

/// The opening: the logo from the launch screen moves aside, the name comes out from behind it,
/// the slogan follows, and the whole picture lifts away to show the app.
struct IntroView: View {
    let finish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var named = false
    @State private var slogan = false

    var body: some View {
        ZStack {
            Theme.Palette.background
            WinterSky()
            HStack(spacing: named ? Theme.Space.m : 0) {
                Image("Logo").resizable().frame(width: 112, height: 112)
                    .scaleEffect(named ? 0.7 : 1)
                    .frame(width: named ? 80 : 112)
                Text(L.appName)
                    .font(.system(size: 40, weight: .bold))
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .fixedSize()
                    .frame(width: named ? 160 : 0, alignment: .leading)
                    .clipped()
            }
            Text(L.slogan)
                .font(.headline)
                .foregroundStyle(Theme.Palette.textSecondary)
                .opacity(slogan ? 1 : 0)
                .offset(y: slogan ? 72 : 88)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: finish)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L.appName)
        .task {
            if reduceMotion {
                named = true
                slogan = true
                try? await Task.sleep(for: .seconds(0.8))
            } else {
                try? await Task.sleep(for: .seconds(0.35))
                withAnimation(.spring(response: 0.7, dampingFraction: 0.82)) { named = true }
                try? await Task.sleep(for: .seconds(0.45))
                withAnimation(.easeOut(duration: 0.4)) { slogan = true }
                try? await Task.sleep(for: .seconds(1.1))
            }
            finish()
        }
    }
}
