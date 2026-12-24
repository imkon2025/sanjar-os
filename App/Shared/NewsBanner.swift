import SwiftUI

/// The announcement as a coloured card: words on the left, a large mark on the right.
struct NewsBanner: View {
    let news: News
    let close: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Each pair is dark enough for white text. The admin page uses the same values.
    private var colors: [Color] {
        let pair: (UInt32, UInt32) = switch news.color {
        case "blue": (0x315CEB, 0x172A72)
        case "red": (0xC23843, 0x5E1620)
        case "gold": (0x9A5B12, 0x4A2A06)
        case "purple": (0x6D46C9, 0x2D1B66)
        default: (0x2F7D5B, 0x14352A)
        }
        return [Color(hex: pair.0), Color(hex: pair.1)]
    }

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                if !news.title.isEmpty { Text(news.title).font(.headline) }
                if !news.text.isEmpty { Text(news.text).font(.subheadline).opacity(0.88) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !news.mark.isEmpty { mark }
        }
        .foregroundStyle(.white)
        .padding(Theme.Space.l)
        .padding(.trailing, Theme.Space.l)
        .frame(minHeight: 112)
        .background(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay(alignment: .topTrailing) {
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(.white.opacity(0.2), in: Circle())
                    .padding(Theme.Space.s)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(L.t("Закрыть", "Пӯшидан"))
        }
    }

    /// Stacked copies give the letters depth; two rings turn around them.
    private var mark: some View {
        let still = reduceMotion || !Motion.endless
        return ZStack {
            Ellipse().stroke(.white.opacity(0.35), lineWidth: 2).frame(width: 104, height: 40).rotationEffect(.degrees(-18))
            Ellipse().stroke(.white.opacity(0.18), lineWidth: 2).frame(width: 96, height: 56).rotationEffect(.degrees(12))
            ZStack {
                ForEach(Array((1...5).reversed()), id: \.self) { depth in
                    Text(news.mark).offset(x: CGFloat(depth), y: CGFloat(depth)).foregroundStyle(.black.opacity(0.25))
                }
                Text(news.mark).foregroundStyle(.white)
            }
            .font(.system(size: 52, weight: .black, design: .rounded))
            .rotationEffect(.degrees(-8))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
        }
        .frame(width: 104, height: 80)
        .phaseAnimator(still ? [false] : [false, true]) { view, up in
            view.offset(y: up ? -4 : 2)
        } animation: { _ in
            .easeInOut(duration: 2)
        }
        .accessibilityHidden(true)
    }
}
