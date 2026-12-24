import SwiftUI
import UIKit

/// Ways into the app from outside: the actions on its Home Screen icon and pictures opened from other apps. Kept until the interface can show them.
@Observable final class Arrivals {
    static let shared = Arrivals()
    enum Action: String, CaseIterable {
        case edit, cutout, camera, batch
        var item: UIApplicationShortcutItem {
            let f = switch self { case .edit: ("Edit a Photo", "slider.horizontal.3"); case .cutout: ("Cut Out", "person.and.background.dotted"); case .camera: ("Camera", "camera"); case .batch: ("Batch Edit", "square.stack.3d.up") }
            return UIApplicationShortcutItem(type: rawValue, localizedTitle: f.0, localizedSubtitle: nil, icon: UIApplicationShortcutIcon(systemImageName: f.1))
        }
    }
    var action: Action?
    fileprivate func note(_ i: UIApplicationShortcutItem) -> Bool { action = Action(rawValue: i.type); return action != nil }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        application.shortcutItems = Arrivals.Action.allCases.map(\.item)
        return true
    }
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let i = options.shortcutItem { _ = Arrivals.shared.note(i) }
        let c = UISceneConfiguration(name: nil, sessionRole: session.role)
        c.delegateClass = SceneDelegate.self
        return c
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, performActionFor item: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) { completionHandler(Arrivals.shared.note(item)) }
}
