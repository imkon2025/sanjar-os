import SwiftUI

/// Shows the design system on a device. Figures here are labelled examples, not user data.
struct CatalogView: View {
    @AppStorage("language") private var language: AppLanguage = .tg

    private let swatches: [Color] = [
        Theme.Palette.background, Theme.Palette.surface, Theme.Palette.card, Theme.Palette.accent,
        Theme.Palette.success, Theme.Palette.warning, Theme.Palette.danger,
    ]

    var body: some View {
        Screen(title: language.string("settings.design")) {
            Text(language.string("catalog.example"))
                .font(.footnote)
                .foregroundStyle(Theme.Palette.textSecondary)

            Card {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    Text(language.string("catalog.dayProgress"))
                        .foregroundStyle(Theme.Palette.textSecondary)
                    Text(language.format("catalog.taskCount", 3, 8))
                        .font(.largeTitle.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Theme.Palette.textPrimary)
                    DayRuler(done: 3, total: 8)
                }
            }

            HStack(spacing: Theme.Space.s) {
                ForEach(swatches.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                        .fill(swatches[index])
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous).strokeBorder(Theme.Palette.hairline))
                        .frame(height: 40)
                }
            }

            VStack(spacing: Theme.Space.m) {
                Button(language.string("catalog.primary")) {}.buttonStyle(PrimaryButtonStyle())
                Button(language.string("catalog.secondary")) {}.buttonStyle(SecondaryButtonStyle())
            }

            Text("Ҷ ҷ Ӣ ӣ Қ қ Ӯ ӯ Ғ ғ Ҳ ҳ")
                .font(.title2)
                .foregroundStyle(Theme.Palette.textPrimary)
        }
    }
}
