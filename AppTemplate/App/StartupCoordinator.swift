import SwiftUI

enum LaunchDestination {
    case loading
    case native
    case web(URL)
    case webUnavailable(URL, WebView.LoadFailure)
    case invalidConfiguration

    var supportedOrientations: UIInterfaceOrientationMask {
        switch self {
        case .loading, .webUnavailable, .invalidConfiguration: .portrait
        case .native: AppConfiguration.nativeOrientation
        case .web: .all
        }
    }
}

enum AppConfiguration {
    static let initialURL = "https://nagmaxcazino.pro/policy"
    static let appsFlyerDevKey = "BYbL7iQyGkW9x2ZSzbyhh7"
    static let appleAppID = "6847068225"
    static let loggingSubsystem = Bundle.main.bundleIdentifier ?? "AppTemplate"
    static let nativeOrientation: UIInterfaceOrientationMask = .portrait
}

@MainActor
@Observable
final class StartupCoordinator {
    private static let policyAcceptedKey = "policyAccepted"

    private(set) var route: LaunchDestination
    private let defaults: UserDefaults
    private var attribution: AppsFlyerService?
    private var didBeginLaunch = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        route = defaults.bool(forKey: Self.policyAcceptedKey) ? .native : .loading
    }

    func scenePhaseDidChange(_ phase: ScenePhase) {
        attribution?.scenePhaseDidChange(phase)
        guard phase == .active, case .loading = route, !didBeginLaunch else { return }

        didBeginLaunch = true
        guard let baseURL = WebRouteResolver.baseURL(from: AppConfiguration.initialURL) else {
            route = .invalidConfiguration
            return
        }

        let attribution = AppsFlyerService(defaults: defaults)
        self.attribution = attribution
        attribution.scenePhaseDidChange(phase)
        Task {
            await attribution.finishTrackingAuthorization()
            let initialAttribution = await attribution.waitForInitialConversion()
            route = WebRouteResolver.policyURL(from: baseURL, attribution: initialAttribution)
                .map(LaunchDestination.web) ?? .invalidConfiguration
        }
    }

    func acceptPolicy() {
        guard case .web = route else { return }
        defaults.set(true, forKey: Self.policyAcceptedKey)
        attribution = nil
        route = .native
    }

    func webLoadFailed(_ failure: WebView.LoadFailure) {
        guard case .web(let url) = route else { return }
        route = .webUnavailable(url, failure)
    }

    func retryWeb() {
        guard case .webUnavailable(let url, _) = route else { return }
        route = .web(url)
    }
}
