import SwiftUI

/// Honest placeholder: says the feature does not exist yet instead of imitating it.
struct NotReadyCard: View {
    let stage: Int
    @AppStorage("language") private var language: AppLanguage = .tg

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Text(language.string("notReady.title"))
                    .font(.headline)
                    .foregroundStyle(Theme.Palette.textPrimary)
                Text(language.format("notReady.stage", stage))
                    .font(.subheadline)
                    .foregroundStyle(Theme.Palette.textSecondary)
            }
        }
    }
}
