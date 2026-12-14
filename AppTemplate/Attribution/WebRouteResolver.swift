import Foundation

enum WebRouteResolver {
    static func policyURL(from baseURL: URL, attribution: AttributionSnapshot) -> URL? {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else { return nil }
        if let attributionQuery = AttributionSnapshot.encode(attribution.queryItems) {
            let existingQuery = components.percentEncodedQuery ?? ""
            components.percentEncodedQuery = existingQuery.isEmpty
                ? attributionQuery
                : existingQuery + "&" + attributionQuery
        }
        return components.url
    }

    static func baseURL(from string: String) -> URL? {
        guard let components = URLComponents(string: string),
              let scheme = components.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil else { return nil }
        return components.url
    }
}
