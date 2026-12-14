import SwiftUI

struct LaunchView: View {
    let launch: LaunchCoordinator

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
    @State private var isPulsing = false

    var body: some View {
        if let icon = UIImage(named: "icon") {
            Image(uiImage: icon)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 250, maxHeight: 250)
                .scaleEffect(isPulsing ? 0.7 : 1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    Color.clear
                        .overlay {
                            Image(uiImage: icon)
                                .resizable()
                                .scaledToFill()
                        }
                        .clipped()
                        .overlay {
                            Rectangle()
                                .fill(.regularMaterial)
                                .opacity(0.7)
                        }
                        .ignoresSafeArea()
                }
                .onAppear {
                    withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
                        isPulsing = true
                    }
                }
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
