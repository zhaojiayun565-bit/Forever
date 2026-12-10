import Foundation
import UIKit
import UserNotifications

/// Handles notification permission at paywall and remote push registration.
@MainActor
enum NotificationAuthorizationManager {
    private static let didRequestAtPaywallKey = "didRequestNotificationsAtPaywall"

    /// Requests alert permission at paywall once; falls back to provisional when denied.
    static func requestAtPaywallIfNeeded() async {
        guard !UserDefaults.standard.bool(forKey: didRequestAtPaywallKey) else {
            await registerForRemoteNotifications()
            return
        }

        UserDefaults.standard.set(true, forKey: didRequestAtPaywallKey)

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        switch settings.authorizationStatus {
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            if granted {
                await registerForRemoteNotifications()
            } else {
                await requestProvisionalAuthorization()
            }
        case .authorized, .provisional, .ephemeral:
            await registerForRemoteNotifications()
        case .denied:
            await requestProvisionalAuthorization()
        @unknown default:
            await registerForRemoteNotifications()
        }
    }

    /// Registers for APNs regardless of alert permission: silent location pushes that keep the
    /// partner's widget fresh need a device token even when banners are declined.
    static func registerForRemoteNotifications() async {
        UIApplication.shared.registerForRemoteNotifications()
    }

    private static func requestProvisionalAuthorization() async {
        let center = UNUserNotificationCenter.current()
        _ = try? await center.requestAuthorization(options: [.provisional])
        await registerForRemoteNotifications()
    }

    /// Shows the system notification prompt, or opens Settings when permission was already decided.
    static func handlePermissionTap() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        switch settings.authorizationStatus {
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            if granted {
                await registerForRemoteNotifications()
            }
        default:
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            await UIApplication.shared.open(url)
        }
    }

    /// Short label for the Me tab permissions row.
    static func permissionStatusLabel() async -> String {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        switch status {
        case .notDetermined:
            return "Not Set"
        case .denied:
            return "Off"
        case .authorized:
            return "On"
        case .provisional:
            return "Provisional"
        case .ephemeral:
            return "On"
        @unknown default:
            return "Unknown"
        }
    }
}
