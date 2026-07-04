import SwiftUI
import AppKit

// AppDelegate is needed because we launch via `swift run` (no app bundle).
// Without .regular activation policy the window would never appear.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct RMXStudioProApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var library = SampleLibrary()
    @StateObject private var player = PreviewPlayer()

    var body: some Scene {
        WindowGroup("RMX Studio Pro") {
            ContentView()
                .environmentObject(library)
                .environmentObject(player)
                .frame(minWidth: 820, minHeight: 520)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open Folder…") {
                    library.promptForFolder()
                }
                .keyboardShortcut("o", modifiers: .command)
            }
        }
    }
}
