import Foundation
import LocalAuthentication

/// Face ID or Touch ID with the device passcode as fallback.
@MainActor
final class AppLock: ObservableObject {
    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: "lock") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "lock") }
    }

    @Published var isLocked: Bool
    private var busy = false

    init() {
        var locked = AppLock.enabled
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uitest") { locked = false }
        #endif
        isLocked = locked
    }

    static var isAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    static func authenticate() async -> Bool {
        let context = LAContext()
        let reason = L.t("Открыть SANJAR OS", "Кушодани SANJAR OS")
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }

    func lock() {
        if AppLock.enabled { isLocked = true }
    }

    func unlock() async {
        guard isLocked, !busy else { return }
        // Without a device passcode there is nothing to check against.
        guard AppLock.isAvailable else { isLocked = false; return }
        busy = true
        defer { busy = false }
        if await AppLock.authenticate() { isLocked = false }
    }
}
