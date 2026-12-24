import TartibData
import SwiftUI

/// The fifth tab: the profile and every module that is not on the tab bar.
struct MeView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        let profile = model.data.profile ?? Profile()
        TartibScreen(title: L.t("Я", "Ман")) {
            NavigationLink(destination: ProfileView()) {
                HStack(spacing: Theme.Space.l) {
                    Avatar(photo: profile.photo, size: 64)
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text(profile.name.isEmpty ? L.t("Мой профиль", "Профили ман") : profile.name)
                            .font(.title3.weight(.semibold)).foregroundStyle(Theme.Palette.textPrimary)
                        Text(profile.job.isEmpty ? L.slogan : profile.job)
                            .font(.subheadline).foregroundStyle(Theme.Palette.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Theme.Palette.softBlue)
                }
                .tartibCard()
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("profile")

            GameCard()

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Theme.Space.m), count: 2), spacing: Theme.Space.m) {
                module(L.t("Клиенты", "Муштариён"), "person.2.fill", model.data.clients.count) { ClientsView() }
                module(L.t("Контент", "Контент"), "film.fill", model.data.contents.count) { ContentStudioView() }
                module(L.t("Календарь", "Тақвим"), "calendar", model.data.events.count) { CalendarView() }
                module(L.t("Идеи", "Идеяҳо"), "lightbulb.fill", model.data.ideas.count) { IdeasView() }
                module(L.t("Привычки", "Одатҳо"), "flame.fill", model.data.habits?.count ?? 0) { HabitsView() }
                module(L.t("Ассистент", "Ёрдамчӣ"), "sparkles", nil) { AssistantView() }
                module(L.t("Поиск", "Ҷустуҷӯ"), "magnifyingglass", nil) { SearchView() }
                module(L.t("Корзина", "Сабад"), "trash.fill", nil) { TrashView() }
                module(L.t("Настройки", "Танзимот"), "gearshape.fill", nil) { SettingsView() }
            }
        }
    }

    private func module<Destination: View>(_ title: String, _ symbol: String, _ count: Int?, @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink(destination: destination()) {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                HStack(alignment: .top) {
                    TartibIcon(symbol: symbol)
                    Spacer()
                    if let count { Text("\(count)").font(.title3.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.Palette.textSecondary) }
                }
                Text(title).font(.body.weight(.medium)).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
            }
            .tartibCard()
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("module-\(title)")
    }
}
