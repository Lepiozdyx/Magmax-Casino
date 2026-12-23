import OSLog
import SwiftUI
import WebKit

struct WebView: UIViewRepresentable {
    let url: URL
    let onReady: () -> Void
    let onAccept: () -> Void
    let onFailure: (PolicyLoadFailure) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onReady: onReady, onAccept: onAccept, onFailure: onFailure)
    }

    private static let policyScript = """
        (function() {
            window.CreateYourselfPolicy = window.CreateYourselfPolicy || {};
            function notifyPolicy(value) {
                window.webkit.messageHandlers.policy.postMessage(value);
            }
            window.CreateYourselfPolicy.recieve = notifyPolicy;
            window.CreateYourselfPolicy.receive = notifyPolicy;
        })();
        """

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.userContentController.addUserScript(
            WKUserScript(source: Self.policyScript, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
        configuration.userContentController.add(context.coordinator, name: "policy")

        let webView = WKWebView(frame: .zero, configuration: configuration)
        let systemVersion = UIDevice.current.systemVersion.replacingOccurrences(of: ".", with: "_")
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS \(systemVersion) like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = true
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.scrollView.bounces = true
        webView.scrollView.contentInsetAdjustmentBehavior = .always
        webView.load(URLRequest(url: url, timeoutInterval: 20))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "policy")
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.stopLoading()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        private let logger = Logger(subsystem: AppsFlyerConfiguration.loggingSubsystem, category: "WebView")
        private let onReady: () -> Void
        private let onAccept: () -> Void
        private let onFailure: (PolicyLoadFailure) -> Void
        private var navigation = PolicyNavigation()

        init(
            onReady: @escaping () -> Void,
            onAccept: @escaping () -> Void,
            onFailure: @escaping (PolicyLoadFailure) -> Void
        ) {
            self.onReady = onReady
            self.onAccept = onAccept
            self.onFailure = onFailure
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onReady()
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            let origin = message.frameInfo.securityOrigin
            guard message.name == "policy",
                  message.frameInfo.isMainFrame,
                  message.body as? String == "accept",
                  navigation.matchesDocumentOrigin(
                      scheme: origin.`protocol`, host: origin.host, port: origin.port
                  ) else { return }

            onAccept()
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction
        ) async -> WKNavigationActionPolicy {
            guard let url = navigationAction.request.url,
                  PolicyNavigation.opensExternally(url) else { return .allow }

            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            return .cancel
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse
        ) async -> WKNavigationResponsePolicy {
            guard navigationResponse.isForMainFrame,
                  let response = navigationResponse.response as? HTTPURLResponse else { return .allow }
            guard navigation.allowMainDocument(response, canDisplay: navigationResponse.canShowMIMEType) else {
                onFailure(.unavailable)
                return .cancel
            }
            return .allow
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            webView.load(navigationAction.request)
            return nil
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            handleNavigationFailure(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            handleNavigationFailure(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            onFailure(.unavailable)
        }

        private func handleNavigationFailure(_ error: any Error) {
            guard let failure = PolicyLoadFailure(navigationError: error) else { return }

            logger.debug("Navigation failed: \(error.localizedDescription, privacy: .private)")
            onFailure(failure)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptAlertPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor () -> Void
        ) {
            guard let presenter = dialogPresenter(for: webView) else {
                completionHandler()
                return
            }

            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
            presenter.present(alert, animated: true)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptConfirmPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor (Bool) -> Void
        ) {
            guard let presenter = dialogPresenter(for: webView) else {
                completionHandler(false)
                return
            }

            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
            presenter.present(alert, animated: true)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptTextInputPanelWithPrompt prompt: String,
            defaultText: String?,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor (String?) -> Void
        ) {
            guard let presenter = dialogPresenter(for: webView) else {
                completionHandler(nil)
                return
            }

            let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
            alert.addTextField { $0.text = defaultText }
            alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak alert] _ in
                completionHandler(alert?.textFields?.first?.text ?? defaultText)
            })
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
            presenter.present(alert, animated: true)
        }

        private func dialogPresenter(for webView: WKWebView) -> UIViewController? {
            guard let window = webView.window, var presenter = window.rootViewController else { return nil }
            while let presented = presenter.presentedViewController {
                presenter = presented
            }
            guard presenter.viewIfLoaded?.window === window,
                  !presenter.isBeingPresented, !presenter.isBeingDismissed,
                  !(presenter is UIAlertController) else { return nil }
            return presenter
        }
    }
}
