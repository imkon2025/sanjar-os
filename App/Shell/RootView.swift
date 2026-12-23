import SanjarData
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("language") private var language = "tg"

    var body: some View {
        TabView {
            tab(L.t("Главная", "Асосӣ"), "house") { TodayView() }
            tab(L.t("Проекты", "Лоиҳаҳо"), "folder") { ProjectsView() }
            tab(L.t("Добавить", "Илова"), "plus.circle") { CaptureView() }
            tab(L.t("Календарь", "Тақвим"), "calendar") { CalendarView() }
            tab("AI", "sparkle.magnifyingglass") { AssistantView() }
        }
        // All texts are read when a view is built, so a new language rebuilds the tree.
        .id(language)
        .environment(\.locale, L.locale)
        .alert(L.t("Ошибка", "Хато"), isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private func tab<Content: View>(_ title: String, _ symbol: String, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack { content() }
            .tabItem { Label(title, systemImage: symbol) }
    }
}

/// Shown when the database cannot be opened. Nothing is ever deleted here.
struct FailureView: View {
    @EnvironmentObject private var model: AppModel
    let reason: String
    @State private var confirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.xl) {
                Text(reason).foregroundStyle(Theme.Palette.textPrimary)
                Button(L.t("Начать с пустой базы", "Оғоз бо пойгоҳи холӣ")) { confirm = true }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(Theme.Space.xl)
        }
        .background(Theme.Palette.background)
        .confirmationDialog(L.t("Старые файлы будут отложены в отдельную папку на телефоне и не удалятся.",
                                "Файлҳои кӯҳна ба ҷузвдони алоҳида гузошта мешаванд ва нест намешаванд."),
                            isPresented: $confirm, titleVisibility: .visible) {
            Button(L.t("Продолжить", "Давом додан")) { model.startOverKeepingOldFiles() }
        }
    }
}
