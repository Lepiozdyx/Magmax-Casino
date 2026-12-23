import SwiftUI

struct LaunchView: View {
    let launch: StartupCoordinator

    var body: some View {
        let route = launch.route
        ZStack {
            switch route {
            case .loading:
                Color.black.ignoresSafeArea()
            case .native:
                MagmaxApp()
            case .web(let url, let isReady):
                WebView(
                    url: url,
                    onReady: {
                        withAnimation(.easeOut(duration: 0.25)) { launch.webReady() }
                    },
                    onAccept: launch.acceptPolicy,
                    onFailure: launch.webLoadFailed
                )
                .background(Color.black.ignoresSafeArea())
                .allowsHitTesting(isReady)
                .task(id: isReady) {
                    guard !isReady else { return }
                    // Limit the initial navigation, including redirects.
                    try? await Task.sleep(for: .seconds(30))
                    guard !Task.isCancelled, launch.route.showsLoading else { return }
                    launch.webLoadFailed(.unavailable)
                }
            case .webUnavailable(_, let failure):
                ContentUnavailableView {
                    Label(
                        failure == .offline ? "No Internet Connection" : "Privacy Policy Unavailable",
                        systemImage: failure == .offline ? "wifi.slash" : "doc.text"
                    )
                } description: {
                    Text("You need to accept the Privacy Policy to use the app. Check your connection and try again.")
                } actions: {
                    Button("Try Again", action: launch.retryWeb)
                        .buttonStyle(.borderedProminent)
                }
            case .invalidConfiguration:
                ContentUnavailableView(
                    "Privacy Policy Unavailable",
                    systemImage: "doc.text",
                    description: Text("The Privacy Policy link is invalid.")
                )
            }
        }
        .overlay {
            if route.showsLoading {
                LoadingView()
                    .transition(.opacity)
            }
        }
        .background {
            RouteWindowConfiguration(route: route)
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
        }
    }
}

private struct LoadingView: View {
    var body: some View {
        GeometryReader { proxy in
            Image("launch-splash")
                .resizable()
                .scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
                .overlay(alignment: .top) {
                    VStack(spacing: 14) {
                        Text("Please wait")
                            .font(F.display(26))
                            .foregroundStyle(M.cream)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        ProgressView()
                            .tint(M.gold)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, proxy.size.height * 0.66)
                }
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
    }
}
