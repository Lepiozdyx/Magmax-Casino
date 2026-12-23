import Foundation
import SwiftUI

enum AppsFlyerConfiguration {
    static let nativeOrientation: UIInterfaceOrientationMask = .portrait
    static let loggingSubsystem = Bundle.main.bundleIdentifier ?? "AppTemplate"
    static let appsFlyerDevKey = "84cQoFfcGt4j2vjWAPvkMb"
    static let policyURL = "https://nagmaxcazino.pro/policy"
    static let appID = "6847068225"
}

struct AttributionStore {
    
    private enum Key {
        static let campaign = "subParams"
        static let appsFlyerID = "afid"
    }

    let defaults: UserDefaults

    var snapshot: AttributionSnapshot {
        let storedParameters = defaults.string(forKey: Key.campaign) ?? ""
        let parameters = storedParameters.split(separator: "&").compactMap { parameter -> URLQueryItem? in
            let pair = parameter.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard pair.count == 2 else { return nil }

            let value = String(pair[1])
            return URLQueryItem(name: String(pair[0]), value: value.removingPercentEncoding ?? value)
        }
        return AttributionSnapshot(
            campaignParameters: parameters,
            appsFlyerID: defaults.string(forKey: Key.appsFlyerID) ?? ""
        )
    }

    func saveCampaign(_ campaign: String?) {
        guard let parts = campaign?.split(separator: "_"), parts.count > 1 else { return }

        let parameters = parts.enumerated().map { index, part in
            URLQueryItem(name: "sub\(index + 1)", value: String(part))
        }
        defaults.set(AttributionSnapshot.encode(parameters), forKey: Key.campaign)
    }

    func saveAppsFlyerID(_ id: String?) {
        defaults.set(id, forKey: Key.appsFlyerID)
    }
}
