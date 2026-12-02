import SwiftUI

@main
struct SmallarizoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuPopoverView()
                .environment(appDelegate.state)
                .environment(\.locale, Formatting.locale)
        } label: {
            Image(nsImage: MenuBarIcon.image)
                .accessibilityLabel("Smallarizo")
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsWindow()
                .environment(appDelegate.state)
                .environment(\.locale, Formatting.locale)
        }
    }
}
