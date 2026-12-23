import SwiftUI

struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(Theme.Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Palette.card, in: shape)
            .overlay(shape.strokeBorder(Theme.Palette.hairline))
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
    }
}

struct ListRow: View {
    let title: String
    let symbol: String

    var body: some View {
        HStack(spacing: Theme.Space.m) {
            Image(systemName: symbol)
                .frame(width: 24)
                .foregroundStyle(Theme.Palette.textSecondary)
            Text(title)
                .foregroundStyle(Theme.Palette.textPrimary)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.footnote)
                .foregroundStyle(Theme.Palette.textSecondary)
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}

/// One tick per task, filled when done. The signature mark of SANJAR OS.
struct DayRuler: View {
    let done: Int
    let total: Int

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            ForEach(0..<max(total, 0), id: \.self) { index in
                Capsule()
                    .fill(index < done ? Theme.Palette.accent : Theme.Palette.hairline)
                    .frame(height: 24)
            }
        }
        .accessibilityElement()
        .accessibilityValue("\(done)/\(total)")
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.Palette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.Palette.accentFill, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Theme.press, value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.Palette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous).strokeBorder(Theme.Palette.hairline))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Theme.press, value: configuration.isPressed)
    }
}

/// Scrolling page on the app background, shared by all screens.
struct Screen<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                content
            }
            .padding(Theme.Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.Palette.background)
        .navigationTitle(title)
    }
}
