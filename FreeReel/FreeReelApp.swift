import SwiftUI
import UIKit

/// Registers the overnight BGProcessingTask before launch finishes
/// (BGTaskScheduler requires registration at startup).
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        OvernightBackground.register()
        return true
    }
}

@main
struct FreeReelApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    var body: some Scene {
        WindowGroup { RootView() }
    }
}

struct RootView: View {
    @StateObject private var store = Store()
    var body: some View {
        TabView {
            CreateView().tabItem { Label("Create", systemImage: "plus.circle") }
            ProjectsView().tabItem { Label("Projects", systemImage: "film.stack") }
            OvernightView().tabItem { Label("Overnight · Free", systemImage: "moon.stars") }
            StudioView().tabItem { Label("Studio · Free", systemImage: "wand.and.stars") }
            LessonsView().tabItem { Label("Learn · Free", systemImage: "graduationcap") }
            SettingsView().tabItem { Label("Settings", systemImage: "gearshape") }
        }.environmentObject(store)
    }
}
