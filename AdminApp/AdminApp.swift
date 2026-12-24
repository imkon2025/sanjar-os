import SwiftUI
import WebKit

/// The admin page as an app of its own: the same page, bundled, so it needs no web hosting.
@main
struct AdminApp: App {
    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(red: 0.957, green: 0.969, blue: 1).ignoresSafeArea()
                Panel()
            }
        }
    }
}

struct Panel: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.keyboardDismissMode = .interactive
        if let file = Bundle.main.url(forResource: "panel", withExtension: "html"),
           let html = try? String(contentsOf: file, encoding: .utf8) {
            // A fixed address of its own, so the saved key survives restarts and updates.
            view.loadHTMLString(html, baseURL: URL(string: "https://admin.tartib.invalid/"))
        }
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        /// Links (the GitHub key page) open in Safari, not inside the app.
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            if action.navigationType == .linkActivated, let url = action.request.url {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            } else {
                decisionHandler(.allow)
            }
        }

        /// Without this a web view answers every confirm() with "no".
        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor (Bool) -> Void) {
            guard var top = webView.window?.rootViewController else { return completionHandler(false) }
            while let next = top.presentedViewController { top = next }
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Не", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "Ҳа", style: .destructive) { _ in completionHandler(true) })
            top.present(alert, animated: true)
        }
    }
}
