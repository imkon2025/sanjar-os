import Charts
import TartibData
import SwiftUI

struct HabitEditor: View {
    let habit: Habit

    var body: some View {
        Editor(habit, title: L.t("Привычка", "Одат"), isValid: { filled($0.title) }) { $habit in
            Section {
                TitleField(label: L.t("Название", "Ном"), text: $habit.title)
                TextField(L.t("Норма: 20 минут, 8 стаканов", "Меъёр: 20 дақиқа, 8 стакан"), text: $habit.goal)
                OptionalDate(label: L.t("Напоминать каждый день", "Ҳар рӯз ёдрас кардан"), date: $habit.remindAt, components: .hourAndMinute)
            }
        }
    }
}

struct HabitsView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("notifications") private var notifications = false
    @State private var editing: Habit?

    var body: some View {
        let now = Date()
        let calendar = Calendar.tartib
        let habits = (model.data.habits ?? []).sorted { $0.createdAt < $1.createdAt }
        let done = habits.filter { $0.isDone(on: now) }.count
        let week = (-6...0).map { offset -> (date: Date, count: Int) in
            let date = calendar.date(byAdding: .day, value: offset, to: now)!
            return (date, habits.filter { $0.isDone(on: date) }.count)
        }
        let month = (0..<calendar.component(.day, from: now)).map { calendar.date(byAdding: .day, value: -$0, to: now)! }

        TartibScreen(title: L.t("Привычки", "Одатҳо")) {
            if habits.isEmpty {
                TartibEmptyState(art: "ArtHabit", title: L.t("Привычек пока нет", "Ҳоло одат нест"),
                                 message: L.t("Отмечайте каждый день и не прерывайте серию.", "Ҳар рӯз қайд кунед ва силсиларо накананд."),
                                 action: L.t("Новая привычка", "Одати нав")) { editing = Habit() }
            } else {
                ZStack {
                    ProgressRing(value: Double(done) / Double(habits.count), lineWidth: 18)
                    VStack(spacing: 0) {
                        Text("\(done * 100 / habits.count)%").font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                        Text(L.t("Сегодня", "Имрӯз")).foregroundStyle(Theme.Palette.textSecondary)
                    }
                }
                .frame(width: 184, height: 184)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Space.s)

                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(habits) { habit in
                        HStack(spacing: Theme.Space.m) {
                            Button {
                                var copy = habit
                                copy.toggle(on: Date())
                                model.save(copy)
                                if copy.isDone(on: Date()) {
                                    Haptic.success()
                                    let left = (model.data.habits ?? []).contains { !$0.isDone(on: Date()) }
                                    Winter.shared.celebrate(dayFinished: !left)
                                }
                            } label: {
                                Image(systemName: habit.isDone(on: now) ? "checkmark.circle.fill" : "circle")
                                    .symbolEffect(.bounce, value: habit.isDone(on: now))
                                    .contentTransition(.symbolEffect(.replace))
                                    .font(.title2)
                                    .foregroundStyle(habit.isDone(on: now) ? Theme.Palette.success : Theme.Palette.softBlue)
                                    .frame(width: 32, height: 44)
                            }
                            .accessibilityLabel(L.t("Выполнено", "Иҷро шуд"))
                            .accessibilityIdentifier("habit-\(habit.title)")
                            .buttonStyle(PressStyle())
                            Button { editing = habit } label: {
                                InfoRow(title: habit.title,
                                        subtitle: [habit.goal, L.t("в этом месяце: \(month.filter { habit.isDone(on: $0) }.count) из \(month.count)",
                                                                   "дар ин моҳ: \(month.filter { habit.isDone(on: $0) }.count) аз \(month.count)")].filter { !$0.isEmpty }.joined(separator: ", "),
                                        value: L.t("\(habit.streak(now: now)) дн.", "\(habit.streak(now: now)) рӯз"),
                                        valueColor: Theme.Palette.accentText)
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                }
                .tartibCard()

                TartibChart(title: L.t("За 7 дней", "Дар 7 рӯз")) {
                    Chart(week, id: \.date) { item in
                        BarMark(x: .value("", item.date, unit: .day), y: .value("", item.count))
                            .cornerRadius(6)
                            .foregroundStyle(Theme.Palette.accent)
                    }
                    .chartYScale(domain: 0...habits.count)
                    .frame(height: 144)
                }
                if !notifications && habits.contains(where: { $0.remindAt != nil }) {
                    EmptyRow(text: L.t("Включите уведомления в настройках, чтобы получать напоминания.",
                                       "Барои гирифтани ёдраскуниҳо огоҳиномаҳоро дар танзимот фаъол кунед."))
                }
            }
        }
        .toolbar { AddButton { editing = Habit() } }
        .sheet(item: $editing) { HabitEditor(habit: $0) }
    }
}
