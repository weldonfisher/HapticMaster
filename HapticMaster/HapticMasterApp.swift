import SwiftUI

@main
struct HapticMasterApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        // .windowStyle(.hiddenTitleBar) // Optional: strict glass look but standard title bar is safer for now
        .windowResizability(.contentSize)
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // @AppStorage defaults are only applied to the SwiftUI binding; non-SwiftUI
        // reads (WebServer.processJson, NotificationWatcher) hit raw UserDefaults
        // and would otherwise see false / nil on a fresh install.
        UserDefaults.standard.register(defaults: [
            "allowWebHaptics": true,
            "systemNotificationsEnabled": true,
            "notificationPattern": "pulse",
            "webServerPort": 3030
        ])

        WebServer.shared.start()
        NotificationWatcher.shared.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        WebServer.shared.stop()
    }
}
