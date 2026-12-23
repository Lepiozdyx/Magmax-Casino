import SwiftUI

enum LaunchDestination {
    case loading
    case native
    case web(URL, isReady: Bool = false)
    case webUnavailable(URL, PolicyLoadFailure)
    case invalidConfiguration

    var showsLoading: Bool {
        switch self {
        case .loading, .web(_, isReady: false): true
        default: false
        }
    }

    var supportedOrientations: UIInterfaceOrientationMask {
        switch self {
        case .native: AppsFlyerConfiguration.nativeOrientation
        case .web(_, isReady: true): .all
        default: .portrait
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
        guard let endpoint = PolicyEndpoint(AppsFlyerConfiguration.policyURL) else {
            route = .invalidConfiguration
            return
        }

        let service = AppsFlyerService(defaults: defaults)
        attribution = service
        service.scenePhaseDidChange(phase)
        Task {
            let snapshot = await service.initialAttribution()
            route = endpoint.url(for: snapshot).map { .web($0) } ?? .invalidConfiguration
        }
    }

    func webReady() {
        guard case .web(let url, isReady: false) = route else { return }
        route = .web(url, isReady: true)
    }

    func acceptPolicy() {
        guard case .web(_, isReady: true) = route else { return }
        defaults.set(true, forKey: Self.policyAcceptedKey)
        attribution = nil
        route = .native
    }

    func webLoadFailed(_ failure: PolicyLoadFailure) {
        guard case .web(let url, _) = route else { return }
        route = .webUnavailable(url, failure)
    }

    func retryWeb() {
        guard case .webUnavailable(let url, _) = route else { return }
        route = .web(url)
    }
}
