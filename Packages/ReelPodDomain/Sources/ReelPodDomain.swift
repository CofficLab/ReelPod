// ReelPodDomain – shared models and events.

import Foundation

#if os(iOS)
import UIKit
#endif

/// Opens system-level settings that users may need to configure for
/// ReelPod to function (iCloud sign-in, app permissions, etc.).
@MainActor
public enum OpenSystemSettings {
    /// Opens the system Settings app to the current app's settings page
    /// (where users can manage iCloud Drive access on iOS).
    public static func appSettings() {
        #if os(iOS)
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
        #endif
    }

    /// Opens iCloud settings so the user can sign in or enable iCloud Drive.
    public static func iCloud() {
        #if os(iOS)
        // App-Prefs:root=CASTLE goes to iCloud settings
        if let url = URL(string: "App-Prefs:root=CASTLE") {
            UIApplication.shared.open(url)
        } else {
            appSettings()
        }
        #endif
    }
}
