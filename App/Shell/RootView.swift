import TartibData
import SwiftUI

struct RootView: View {
    private enum Tab: Hashable { case today, projects, add, finance, me }

    @EnvironmentObject private var model: AppModel
    @AppStorage("language") private var language = "tg"
    @State private var selection = Tab.today
    @State private var adding = false
    @ObservedObject private var winter = Winter.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        // TartibTabBar: the system bar, with the middle item opening quick add instead of a screen.
        TabView(selection: Binding(get: { selection }, set: { new in
            if new == .add {
                Haptic.tap()
                adding = true
            } else {
                selection = new
            }
        })) {
            tab(.today, L.t("Сегодня", "Имрӯз"), "house.fill") { TodayView() }
            tab(.projects, L.t("Проекты", "Лоиҳаҳо"), "folder.fill") { ProjectsView() }
            tab(.add, L.t("Добавить", "Илова"), "plus.circle.fill") { Color.clear }
            tab(.finance, L.t("Финансы", "Молия"), "dollarsign.circle.fill") { FinanceView() }
            tab(.me, L.t("Я", "Ман"), "person.fill") { MeView() }
        }
        .overlay { WinterFront() }
        .overlay { if winter.blanket { SnowBlanket().transition(.opacity) } }
        .background(TouchSpy())
        .sheet(isPresented: $adding) { CaptureView() }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { winter.appeared() }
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

    private func tab<Content: View>(_ tag: Tab, _ title: String, _ symbol: String, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack { content() }
            .tabItem { Label(title, systemImage: symbol) }
            .tag(tag)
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
