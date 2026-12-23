import SwiftUI

/// One tick per task, filled when done. The signature mark of SANJAR OS.
struct DayRuler: View {
    let done: Int
    let total: Int

    var body: some View {
        // Above 40 tasks the ticks would be too thin to count, so they become proportional.
        let ticks = min(max(total, 0), 40)
        let filled = total > 40 ? done * 40 / total : done
        HStack(spacing: ticks > 20 ? 2 : Theme.Space.xs) {
            ForEach(0..<ticks, id: \.self) { index in
                Capsule()
                    .fill(index < filled ? Theme.Palette.accent : Theme.Palette.hairline)
                    .frame(height: 24)
            }
        }
        .accessibilityElement()
        .accessibilityValue("\(done)/\(total)")
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.Palette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.Palette.accentFill, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Theme.press, value: configuration.isPressed)
    }
}

/// Grouped list on the app background, shared by all screens.
struct ScreenList<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        List {
            Group { content }
                .listRowBackground(Theme.Palette.card)
                .listRowSeparatorTint(Theme.Palette.hairline)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.Palette.background)
        .navigationTitle(title)
    }
}

/// An empty list says what belongs here.
struct EmptyRow: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Theme.Palette.textSecondary)
    }
}

/// Title, a secondary line and an optional trailing value.
struct InfoRow: View {
    let title: String
    var subtitle = ""
    var value = ""
    var valueColor = Theme.Palette.textSecondary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.m) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(title).foregroundStyle(Theme.Palette.textPrimary).lineLimit(2)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.footnote).foregroundStyle(Theme.Palette.textSecondary).lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            if !value.isEmpty {
                Text(value).monospacedDigit().foregroundStyle(valueColor)
            }
        }
        .contentShape(Rectangle())
    }
}
