import Foundation

struct PolicyEndpoint {
    private let baseURL: URL

    init?(_ address: String) {
        guard let components = URLComponents(string: address),
              let scheme = components.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              let url = components.url else { return nil }
        baseURL = url
    }

    func url(for attribution: AttributionSnapshot) -> URL? {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else { return nil }
        if let query = AttributionSnapshot.encode(attribution.queryItems) {
            let existing = components.percentEncodedQuery ?? ""
            components.percentEncodedQuery = existing.isEmpty ? query : existing + "&" + query
        }
        return components.url
    }
}
