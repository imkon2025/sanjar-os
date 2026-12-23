import SwiftUI
import UIKit

// MARK: Surfaces

extension View {
    /// TartibCard: the white rounded surface with a soft blue shadow.
    func tartibCard(padding: CGFloat = Theme.Space.l) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Palette.card.opacity(0.88), in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).strokeBorder(.white, lineWidth: 1))
            .shadow(color: Color(hex: 0x315CEB).opacity(0.10), radius: 16, y: 8)
            .snowCap()
    }

    /// TartibSheet: every sheet opens on the same background.
    func tartibSheet() -> some View {
        presentationBackground(Theme.Palette.background)
            .presentationDragIndicator(.visible)
            .preferredColorScheme(.light)
    }
}

/// A scrolling screen of cards.
struct TartibScreen<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.l) { content }
                .padding(.horizontal, Theme.Space.l)
                .padding(.bottom, Theme.Space.xxl)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { WinterSky() }
        .navigationTitle(title)
    }
}

/// TartibHeader: a section title with an optional action on the right.
struct TartibHeader: View {
    let title: String
    var action = ""
    var perform: () -> Void = {}

    var body: some View {
        HStack {
            Text(title).font(.headline).foregroundStyle(Theme.Palette.textPrimary)
            Spacer()
            if !action.isEmpty {
                Button(action, action: perform).font(.subheadline)
            }
        }
    }
}

// MARK: Buttons and fields

/// TartibButton.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.hero, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Theme.press, value: configuration.isPressed)
    }
}

/// Cards and tiles that open something shrink a little when pressed.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(Theme.press, value: configuration.isPressed)
    }
}

/// TartibTextField: a rounded field outside forms.
struct TartibTextField: View {
    let prompt: String
    @Binding var text: String
    var symbol = ""
    var id = ""

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            if !symbol.isEmpty { Image(systemName: symbol).foregroundStyle(Theme.Palette.textSecondary) }
            TextField(prompt, text: $text).accessibilityIdentifier(id)
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .foregroundStyle(Theme.Palette.softBlue)
                    .accessibilityLabel(L.t("Очистить", "Пок кардан"))
            }
        }
        .padding(.horizontal, Theme.Space.l)
        .frame(minHeight: 48)
        .background(Theme.Palette.card, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
        .shadow(color: Color(hex: 0x315CEB).opacity(0.06), radius: 8, y: 4)
    }
}

struct TartibSearchBar: View {
    @Binding var query: String
    var prompt = L.t("Поиск", "Ҷустуҷӯ")

    var body: some View { TartibTextField(prompt: prompt, text: $query, symbol: "magnifyingglass", id: "search") }
}

/// A row of filter capsules.
struct Chips<Value: Hashable>: View {
    private struct Option: Identifiable {
        let id: Value
        let label: String
    }

    private let options: [Option]
    @Binding var selection: Value

    init(options: [(Value, String)], selection: Binding<Value>) {
        self.options = options.map { Option(id: $0.0, label: $0.1) }
        _selection = selection
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Space.s) {
                ForEach(options) { option in
                    let selected = option.id == selection
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { selection = option.id }
                    } label: {
                        Text(option.label)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(selected ? .white : Theme.Palette.textSecondary)
                            .padding(.horizontal, Theme.Space.l)
                            .frame(minHeight: 36)
                            .background(selected ? Theme.Palette.accent : Theme.Palette.card, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: Data

/// TartibIcon: an SF Symbol on a tinted rounded square.
struct TartibIcon: View {
    let symbol: String
    var color = Theme.Palette.accent
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct TartibProgressBar: View {
    let value: Double
    var color = Theme.Palette.accent

    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(color.opacity(0.14))
                .overlay(alignment: .leading) {
                    Capsule().fill(color).frame(width: proxy.size.width * min(max(value, 0), 1))
                }
        }
        .frame(height: 8)
        .animation(.snappy, value: value)
        .accessibilityElement()
        .accessibilityValue("\(Int(value * 100))%")
    }
}

struct ProgressRing: View {
    let value: Double
    var lineWidth: CGFloat = 14

    var body: some View {
        ZStack {
            Circle().stroke(Theme.Palette.lightBlue, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(value, 0), 1))
                .stroke(Theme.Palette.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .animation(.snappy, value: value)
        .accessibilityHidden(true)
    }
}

/// TartibChart: the card around every chart.
struct TartibChart<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            TartibHeader(title: title)
            content
        }
        .tartibCard()
    }
}

/// TartibEmptyState: art, what belongs here and the action that adds it.
struct TartibEmptyState: View {
    var art = ""
    var symbol = "tray"
    let title: String
    var message = ""
    var action = ""
    var perform: () -> Void = {}

    var body: some View {
        VStack(spacing: Theme.Space.m) {
            if art.isEmpty { TartibIcon(symbol: symbol, size: 64) }
            else {
                ZStack(alignment: .bottom) {
                    Image(art).resizable().scaledToFit().frame(height: 128).padding(.bottom, Theme.Space.s)
                    Ellipse().fill(.white).frame(width: 184, height: 28)
                        .shadow(color: Color(hex: 0x5C7FD6).opacity(0.3), radius: 6, y: 3)
                    Ellipse().fill(.white).frame(width: 72, height: 30).offset(x: -54, y: -6)
                    Ellipse().fill(.white).frame(width: 56, height: 22).offset(x: 60, y: -4)
                }
                .overlay(alignment: .topTrailing) { Image(systemName: "snowflake").foregroundStyle(Theme.Palette.softBlue) }
                .overlay(alignment: .leading) { Image(systemName: "snowflake").font(.caption).foregroundStyle(Theme.Palette.softBlue).offset(x: -18, y: -18) }
                .accessibilityHidden(true)
            }
            Text(title).font(.title3.weight(.semibold)).foregroundStyle(Theme.Palette.textPrimary)
            if !message.isEmpty { Text(message).font(.subheadline).foregroundStyle(Theme.Palette.textSecondary) }
            if !action.isEmpty {
                Button(action, action: perform).buttonStyle(PrimaryButtonStyle()).padding(.top, Theme.Space.s)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.xl)
    }
}

/// One tick per task, filled when done. The signature mark of TARTIB.
struct DayRuler: View {
    let done: Int
    let total: Int
    var color = Theme.Palette.accent

    var body: some View {
        // Above 40 tasks the ticks would be too thin to count, so they become proportional.
        let ticks = min(max(total, 0), 40)
        let filled = total > 40 ? done * 40 / total : done
        HStack(spacing: ticks > 20 ? 2 : Theme.Space.xs) {
            ForEach(0..<ticks, id: \.self) { index in
                Capsule()
                    .fill(index < filled ? color : color.opacity(0.18))
                    .frame(height: 16)
            }
        }
        .accessibilityElement()
        .accessibilityValue("\(done)/\(total)")
    }
}

// MARK: Lists

/// Grouped list on the app background, for detail and settings screens.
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
        .background { WinterSky() }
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

enum Haptic {
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
}
