import SwiftUI

enum LaunchDestination {
    case loading
    case native
    case web(URL)
    case webUnavailable(URL, PolicyLoadFailure)
    case invalidConfiguration

    var supportedOrientations: UIInterfaceOrientationMask {
        switch self {
        case .loading, .webUnavailable, .invalidConfiguration: .portrait
        case .native: AppConfiguration.nativeOrientation
        case .web: .all
        }
    }
}

@MainActor
@Observable
final class StartupCoordinator {
    private static let policyAcceptedKey = "policyAccepted"

    private(set) var route: LaunchDestination
    private let defaults: UserDefaults
    private var attribution: AppsFlyerService?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        route = defaults.bool(forKey: Self.policyAcceptedKey) ? .native : .loading
    }

    func scenePhaseDidChange(_ phase: ScenePhase) {
        if let attribution {
            attribution.scenePhaseDidChange(phase)
            return
        }
        guard phase == .active, case .loading = route else { return }
        guard let endpoint = PolicyEndpoint(AppConfiguration.initialURL) else {
            route = .invalidConfiguration
            return
        }

        // Retain the service across foreground changes until the policy is accepted.
        let service = AppsFlyerService(defaults: defaults)
        attribution = service
        service.scenePhaseDidChange(phase)
        Task {
            let snapshot = await service.initialAttribution()
            route = endpoint.url(for: snapshot).map(LaunchDestination.web) ?? .invalidConfiguration
        }
    }

    func acceptPolicy() {
        guard case .web = route else { return }
        defaults.set(true, forKey: Self.policyAcceptedKey)
        attribution = nil
        route = .native
    }

    func webLoadFailed(_ failure: PolicyLoadFailure) {
        guard case .web(let url) = route else { return }
        route = .webUnavailable(url, failure)
    }

    func retryWeb() {
        guard case .webUnavailable(let url, _) = route else { return }
        route = .web(url)
    }
}
