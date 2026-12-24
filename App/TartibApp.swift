import SwiftUI

@main
struct TartibApp: App {
    @Environment(\.scenePhase) private var phase
    @StateObject private var model = AppModel()
    @StateObject private var lock = AppLock()
    @State private var cover = PrivacyCover()
    /// Screens are not built until the first successful unlock.
    @State private var entered = false
    /// Ask for Face ID once per return to the app, so that cancelling does not loop.
    @State private var promptPending = true
    /// The opening animation plays once per cold start. UI tests go straight to the app.
    @State private var intro = !ProcessInfo.processInfo.arguments.contains("-uitest")

    var body: some Scene {
        WindowGroup {
            content
                .overlay {
                    if intro {
                        IntroView { withAnimation(.easeInOut(duration: 0.45)) { intro = false } }
                            .transition(.opacity.combined(with: .scale(scale: 1.06)))
                    }
                }
                .environmentObject(model)
                .preferredColorScheme(.light)
                .tint(Theme.Palette.accent)
                .onChange(of: lock.isLocked, initial: true) { _, locked in
                    if !locked {
                        entered = true
                        cover.hide()
                        model.open()
                    }
                }
                .onChange(of: phase, initial: true) { _, phase in
                    switch phase {
                    case .background:
                        lock.lock()
                        promptPending = true
                        model.clearPreviews()
                        cover.show(lock)
                    case .inactive:
                        if entered { cover.show(lock) }
                    case .active:
                        if !lock.isLocked {
                            cover.hide()
                        } else if promptPending {
                            promptPending = false
                            Task { await lock.unlock() }
                        }
                    @unknown default:
                        break
                    }
                }
        }
    }

    /// UI tests start on the home screen unless they test registration itself.
    private var skipRegistration: Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-uitest") && !arguments.contains("-registration")
        #else
        return false
        #endif
    }

    @ViewBuilder private var content: some View {
        if !entered {
            LockView(lock: lock)
        } else {
            switch model.phase {
            case .loading:
                // A skeleton of the home screen while the database opens.
                TartibScreen(title: "") {
                    ForEach(0..<4, id: \.self) { _ in
                        VStack(alignment: .leading) { Text("TARTIB TARTIB"); Text("TARTIB TARTIB TARTIB TARTIB") }.tartibCard()
                    }
                }
                .redacted(reason: .placeholder)
            case .ready:
                if model.data.profile == nil && !skipRegistration { RegistrationView() }
                else { RootView() }
            case .failed(let reason): FailureView(reason: reason)
            }
        }
    }
}
