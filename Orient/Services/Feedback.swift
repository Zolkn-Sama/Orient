import SwiftUI
#if canImport(AppKit)
import AppKit
#else
import UIKit
#endif

/// Son (Mac) ou vibration (iPhone) pour les célébrations.
enum Feedback {
    static func celebrate() {
        #if canImport(AppKit)
        NSSound(named: "Glass")?.play()
        #else
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }

    /// Ouvre les réglages de notifications du système.
    static var notificationSettingsURL: URL? {
        #if canImport(AppKit)
        URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        #else
        URL(string: UIApplication.openNotificationSettingsURLString)
        #endif
    }
}
