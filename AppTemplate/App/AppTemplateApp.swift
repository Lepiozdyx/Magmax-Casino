import SwiftUI

@main
struct AppTemplateApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var launch = StartupCoordinator()

    var body: some Scene {
        WindowGroup {
            LaunchView(launch: launch)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            launch.scenePhaseDidChange(phase)
        }
    }
}
