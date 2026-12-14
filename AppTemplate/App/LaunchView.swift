import SwiftUI

struct LaunchView: View {
    let launch: StartupCoordinator

    var body: some View {
        let route = launch.route
        Group {
            switch route {
            case .loading:
                LoadingView()
            case .native:
                MagmaxApp()
            case .web(let url):
                ZStack {
                    Color.black.ignoresSafeArea()
                    WebView(url: url, onAccept: launch.acceptPolicy, onFailure: launch.webLoadFailed)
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
