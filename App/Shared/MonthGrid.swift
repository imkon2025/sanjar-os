import SwiftUI

extension Calendar {
    /// Weeks start on Monday.
    static var tartib: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        return calendar
    }
}

/// The month view of the calendar and of the content studio.
struct MonthGrid: View {
    @Binding var month: Date
    @Binding var selected: Date
    /// Start of every day that has something.
    let busy: Set<Date>
    private let calendar = Calendar.tartib

    var body: some View {
        let start = calendar.dateInterval(of: .month, for: month)!.start
        let count = calendar.range(of: .day, in: .month, for: month)!.count
        let offset = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let weekdays = L.t("Пн Вт Ср Чт Пт Сб Вс", "Дш Сш Чш Пш Ҷм Шн Яш").split(separator: " ").map(String.init)

        VStack(spacing: Theme.Space.s) {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 32) }
                    .buttonStyle(PressStyle())
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year().locale(L.locale))).font(.headline)
                Spacer()
                Button { shift(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 32) }
                    .buttonStyle(PressStyle())
            }
            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { Text($0).font(.caption).foregroundStyle(Theme.Palette.textSecondary).frame(maxWidth: .infinity) }
            }
            // One list with one id per cell: blanks before the first day, then the days.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: Theme.Space.xs) {
                ForEach(0..<(offset + count), id: \.self) { cell in
                    if cell < offset {
                        Color.clear.frame(height: 40)
                    } else {
                        DayCell(date: calendar.date(byAdding: .day, value: cell - offset, to: start)!, selected: $selected, busy: busy)
                    }
                }
            }
        }
        .buttonStyle(.borderless)
        .tartibCard(padding: Theme.Space.m)
    }

    private func shift(_ months: Int) {
        month = calendar.date(byAdding: .month, value: months, to: month)!
        selected = calendar.dateInterval(of: .month, for: month)!.start
    }
}

struct DayCell: View {
    let date: Date
    @Binding var selected: Date
    let busy: Set<Date>
    private let calendar = Calendar.tartib

    var body: some View {
        let chosen = calendar.isDate(date, inSameDayAs: selected)
        Button { selected = date } label: {
            VStack(spacing: 2) {
                Text("\(calendar.component(.day, from: date))")
                    .monospacedDigit()
                    .fontWeight(calendar.isDateInToday(date) ? .bold : .regular)
                    .foregroundStyle(chosen ? .white : calendar.isDateInToday(date) ? Theme.Palette.accentText : Theme.Palette.textPrimary)
                Circle().fill(busy.contains(calendar.startOfDay(for: date)) ? (chosen ? .white : Theme.Palette.accent) : .clear).frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(chosen ? Theme.Palette.accent : calendar.isDateInToday(date) ? Theme.Palette.lightBlue : .clear,
                        in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .overlay(alignment: .topTrailing) {
                if calendar.isDateInToday(date) {
                    Image(systemName: "snowflake").font(.system(size: 9, weight: .bold))
                        .foregroundStyle(chosen ? .white : Theme.Palette.accent).padding(2)
                        .accessibilityHidden(true)
                }
            }
        }
            .buttonStyle(PressStyle())
    }
}
