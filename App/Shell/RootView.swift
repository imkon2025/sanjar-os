import SwiftUI

struct RootView: View {
    @AppStorage("language") private var language: AppLanguage = .tg

    var body: some View {
        TabView {
            tab("tab.home", "house") { HomeView() }
            tab("tab.projects", AppModule.projects.symbol) { ModuleView(module: .projects) }
            tab("tab.capture", "plus.circle") {
                Screen(title: language.string("tab.capture")) { NotReadyCard(stage: 3) }
            }
            tab("tab.calendar", AppModule.calendar.symbol) { ModuleView(module: .calendar) }
            tab("tab.ai", AppModule.ai.symbol) { ModuleView(module: .ai) }
        }
        .tint(Theme.Palette.accent)
    }

    private func tab<Content: View>(_ key: String, _ symbol: String, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack { content() }
            .tabItem { Label(language.string(key), systemImage: symbol) }
    }
}

struct ModuleView: View {
    let module: AppModule
    @AppStorage("language") private var language: AppLanguage = .tg

    var body: some View {
        Screen(title: language.string(module.titleKey)) {
            NotReadyCard(stage: module.stage)
        }
    }
}
