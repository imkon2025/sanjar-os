import SwiftUI

/// The way into TARTIB: BUSINESS LIFE, shown on the home screen and on the fifth tab.
struct GameCard: View {
    @EnvironmentObject private var model: AppModel
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            HStack(spacing: Theme.Space.l) {
                Image(systemName: "gamecontroller.fill").font(.largeTitle)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text("TARTIB: BUSINESS LIFE").font(.headline)
                    Text(L.t("Игра: начните с нуля", "Бозӣ: аз сифр оғоз кунед")).font(.subheadline)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(Theme.Space.l)
            .background(Theme.hero, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("businessLife")
        .fullScreenCover(isPresented: $open) { BusinessLifeView(directory: model.gameDirectory) }
    }
}
