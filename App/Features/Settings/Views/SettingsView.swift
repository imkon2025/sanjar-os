import SwiftUI

struct SettingsView: View {
    @AppStorage("language") private var language: AppLanguage = .tg

    var body: some View {
        Screen(title: language.string("settings")) {
            Card {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    Text(language.string("settings.language"))
                        .foregroundStyle(Theme.Palette.textSecondary)
                    Picker(language.string("settings.language"), selection: $language) {
                        ForEach(AppLanguage.allCases) { Text($0.nativeName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            Card {
                NavigationLink {
                    CatalogView()
                } label: {
                    ListRow(title: language.string("settings.design"), symbol: "paintpalette")
                }
                .buttonStyle(.plain)
            }
        }
    }
}
