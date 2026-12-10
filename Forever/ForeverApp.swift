//
//  ForeverApp.swift
//  Forever
//
//  Created by Jia Yun Zhao on 2026-04-02.
//

import Kingfisher
import SwiftData
import SwiftUI

@main
struct ForeverApp: App {
    // INJECT THE APP DELEGATE HERE
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    @State private var appState = AppStateManager()

    init() {
        ForeverFont.configureGlobalAppearance()
        ForeverFont.verifyFontsLoaded()
        #if DEBUG
        if !ScreenshotLaunchArgument.isScreenshotMode {
            SubscriptionManager.configure()
        }
        #else
        SubscriptionManager.configure()
        #endif
        let cache = ImageCache.default
        cache.memoryStorage.config.totalCostLimit = 50 * 1024 * 1024
        cache.diskStorage.config.sizeLimit = 250 * 1024 * 1024
        cache.diskStorage.config.expiration = .days(30)
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ScreenshotLaunchArgument.isScreenshotMode {
                screenshotModeContent
            } else {
                mainAppContent
            }
            #else
            mainAppContent
            #endif
        }
        .modelContainer(SharedDatabase.shared)
    }
    
    @ViewBuilder
    private var mainAppContent: some View {
        ContentView()
            .environment(\.font, ForeverFont.body(.body))
            .environment(appState)
            .environment(SubscriptionManager.shared)
            .task {
                SubscriptionManager.shared.start()
            }
    }
    
    #if DEBUG
    @ViewBuilder
    private var screenshotModeContent: some View {
        if let screenName = ScreenshotLaunchArgument.screenName(),
           let screen = ScreenshotScreen(rawValue: screenName) {
            ScreenshotRootView(screen: screen)
                .environment(\.font, ForeverFont.body(.body))
        } else {
            // Default to "us" screen if no valid screen specified
            ScreenshotRootView(screen: .us)
                .environment(\.font, ForeverFont.body(.body))
        }
    }
    #endif
}
