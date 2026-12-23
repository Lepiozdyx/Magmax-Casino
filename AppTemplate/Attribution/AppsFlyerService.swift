import AppsFlyerLib
import AppTrackingTransparency
import Foundation
import OSLog
import SwiftUI

@MainActor
final class AppsFlyerService: NSObject, AppsFlyerLibDelegate {
    private let store: AttributionStore
    private let sdk = AppsFlyerLib.shared()
    private let logger = Logger(subsystem: AppsFlyerConfiguration.loggingSubsystem, category: "AppsFlyer")

    private var isActive = false
    private var didFinishTrackingAuthorization = false
    private var didStartForegroundSession = false
    private var didReceiveConversion = false
    private var conversionWaiter: CheckedContinuation<AttributionSnapshot, Never>?
    private var conversionTimeout: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        store = AttributionStore(defaults: defaults)
        super.init()

        #if DEBUG
        sdk.isDebug = true
        #endif
        sdk.initialize(devKey: AppsFlyerConfiguration.appsFlyerDevKey, appId: AppsFlyerConfiguration.appID)
        sdk.delegate = self
        sdk.registerSessionReadyListener { [weak self] in
            Task { @MainActor in
                self?.startSessionIfReady()
            }
        }
    }

    func scenePhaseDidChange(_ phase: ScenePhase) {
        isActive = phase == .active
        if phase == .background {
            didStartForegroundSession = false
        }
        startSessionIfReady()
    }

    func initialAttribution() async -> AttributionSnapshot {
        if isActive, ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
            _ = await ATTrackingManager.requestTrackingAuthorization()
        }
        didFinishTrackingAuthorization = true
        startSessionIfReady()

        guard !didReceiveConversion else { return store.snapshot }

        return await withCheckedContinuation { continuation in
            conversionWaiter = continuation
            conversionTimeout = Task { [weak self] in
                do {
                    try await Task.sleep(for: .seconds(5))
                    self?.finishConversionWait()
                } catch {
                    // The conversion callback ended the wait.
                }
            }
        }
    }

    nonisolated func onConversionDataSuccess(_ conversionInfo: [AnyHashable: Any]) {
        let campaign = conversionInfo["campaign"] as? String
        Task { @MainActor in
            self.store.saveCampaign(campaign)
            self.didReceiveConversion = true
            self.finishConversionWait()
        }
    }

    nonisolated func onConversionDataFail(_ error: any Error) {
        logger.debug("Conversion data unavailable: \(error.localizedDescription, privacy: .private)")
    }

    private func startSessionIfReady() {
        guard isActive, didFinishTrackingAuthorization, !didStartForegroundSession,
              sdk.isSessionReady() else { return }

        didStartForegroundSession = true
        sdk.start()
        store.saveAppsFlyerID(sdk.getAppsFlyerUID())
    }

    private func finishConversionWait() {
        conversionTimeout?.cancel()
        conversionTimeout = nil
        let waiter = conversionWaiter
        conversionWaiter = nil
        waiter?.resume(returning: store.snapshot)
    }
}
