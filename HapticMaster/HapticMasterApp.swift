import SwiftUI

@main
struct HapticMasterApp: App {
    static let mainWindowID = "main"
    
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup(id: Self.mainWindowID) {
            ContentView()
        }
        // .windowStyle(.hiddenTitleBar) // Optional: strict glass look but standard title bar is safer for now
        .windowResizability(.contentSize)
        
        // LSUIElement hides the Dock icon, so closing the window leaves the app
        // running with nothing on screen to reopen or quit it. This is that
        // missing affordance.
        MenuBarExtra("Haptic Master", systemImage: "magicmouse.fill") {
            MenuBarContent()
        }
    }
}

struct MenuBarContent: View {
    @ObservedObject private var webServer = WebServer.shared
    @Environment(\.openWindow) private var openWindow
    
    var body: some View {
        Text(webServer.isConnected ? webServer.status : "Bridge offline")
        
        Divider()
        
        Button("Open Haptic Master") {
            NSApp.activate(ignoringOtherApps: true)
            // Reuse the window that is already open; a WindowGroup would
            // otherwise spawn a duplicate every time this is picked.
            if let window = NSApp.windows.first(where: { $0.canBecomeMain }) {
                window.makeKeyAndOrderFront(nil)
            } else {
                openWindow(id: HapticMasterApp.mainWindowID)
            }
        }
        
        Divider()
        
        Button("Quit Haptic Master") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // @AppStorage supplies its default to the view only - it never writes
        // the key. UserDefaults.bool(forKey:) returns false for an absent key,
        // so WebServer's gate read false while the UI toggle showed on, and
        // every browser haptic was silently dropped. Registering the defaults
        // makes the stored value agree with what the UI displays.
        UserDefaults.standard.register(defaults: [
            "allowWebHaptics": true,
            "systemNotificationsEnabled": true,
            "notificationPattern": "pulse"
        ])
        
        WebServer.shared.start()
        NotificationWatcher.shared.start()
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        WebServer.shared.stop()
    }
}
