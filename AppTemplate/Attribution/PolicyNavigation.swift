import Foundation

enum PolicyLoadFailure {
    case offline
    case unavailable

    init?(navigationError: Error) {
        let code = (navigationError as? URLError)?.code
        guard code != .cancelled else { return nil }
        self = code == .notConnectedToInternet ? .offline : .unavailable
    }
}

struct PolicyNavigation {
    private static let inAppSchemes: Set<String> = ["http", "https", "about", "data", "file"]
    private var documentURL: URL?

    static func opensExternally(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return !inAppSchemes.contains(scheme)
    }

    mutating func allowMainDocument(_ response: HTTPURLResponse, canDisplay: Bool) -> Bool {
        guard canDisplay, (200...299).contains(response.statusCode),
              response.statusCode != 204, response.statusCode != 205 else { return false }

        // Trust the first displayable response after redirects, never a subsequent link.
        if documentURL == nil {
            documentURL = response.url
        }
        return true
    }

    func matchesDocumentOrigin(scheme: String, host: String, port: Int) -> Bool {
        guard let documentURL, let documentScheme = documentURL.scheme?.lowercased(),
              scheme.lowercased() == documentScheme,
              host.lowercased() == documentURL.host?.lowercased() else { return false }

        let defaultPort = documentScheme == "https" ? 443 : 80
        return (port == 0 ? defaultPort : port) == (documentURL.port ?? defaultPort)
    }
}
