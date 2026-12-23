import SwiftUI
import UIKit

struct LockView: View {
    @ObservedObject var lock: AppLock

    var body: some View {
        VStack(spacing: Theme.Space.xl) {
            Image(systemName: "lock")
                .font(.largeTitle)
                .foregroundStyle(Theme.Palette.textSecondary)
            VStack(spacing: Theme.Space.s) {
                Text(L.appName)
                    .font(.title2.weight(.medium))
                    .foregroundStyle(Theme.Palette.textPrimary)
                Text(L.slogan)
                    .font(.subheadline)
                    .foregroundStyle(Theme.Palette.textSecondary)
            }
            if lock.isLocked {
                Button(L.t("Разблокировать", "Кушодан")) { Task { await lock.unlock() } }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(Theme.Space.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Palette.background)
    }
}

/// A separate window, so that open sheets and previews are covered too.
@MainActor
final class PrivacyCover {
    private var window: UIWindow?

    func show(_ lock: AppLock) {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.overrideUserInterfaceStyle = .light
        window.rootViewController = UIHostingController(rootView: LockView(lock: lock))
        window.isHidden = false
        self.window = window
    }

    func hide() {
        window?.isHidden = true
        window = nil
    }
}
