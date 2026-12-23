import SwiftUI

struct HomeView: View {
    @AppStorage("language") private var language: AppLanguage = .tg

    private let modules: [AppModule] = [.clients, .content, .ideas, .finance]

    var body: some View {
        Screen(title: language.string("module.today")) {
            Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(language.locale)))
                .foregroundStyle(Theme.Palette.textSecondary)

            NotReadyCard(stage: AppModule.today.stage)

            Card {
                VStack(spacing: 0) {
                    ForEach(modules) { module in
                        NavigationLink {
                            ModuleView(module: module)
                        } label: {
                            ListRow(title: language.string(module.titleKey), symbol: module.symbol)
                        }
                    }
                    NavigationLink {
                        SettingsView()
                    } label: {
                        ListRow(title: language.string("settings"), symbol: "gearshape")
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}
