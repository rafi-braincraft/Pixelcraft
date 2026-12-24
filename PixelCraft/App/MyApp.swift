import SwiftUI

@main struct MyApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
