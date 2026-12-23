import SwiftUI

@main
struct SanjarOSApp: App {
    var body: some Scene {
        WindowGroup {
            content.preferredColorScheme(.dark)
        }
    }

    @ViewBuilder private var content: some View {
        #if DEBUG
        // Lets the CI screenshot the design system: launch with `-screen catalog`.
        if UserDefaults.standard.string(forKey: "screen") == "catalog" {
            NavigationStack { CatalogView() }
        } else {
            RootView()
        }
        #else
        RootView()
        #endif
    }
}
