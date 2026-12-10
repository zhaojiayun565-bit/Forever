import SwiftUI
import UIKit
import UserNotifications

enum AppTab: Hashable, CaseIterable {
    case home, map, questions, me

    /// Position in the tab bar; case order matches the `TabView` order.
    var tabBarIndex: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

struct ContentView: View {
    @Environment(AppStateManager.self) private var state
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("hasSkippedPairing") private var hasSkippedPairing = false
    @Environment(\.scenePhase) var scenePhase
    @State private var showDrawingBoard = false
    @State private var showSplash = true
    @State private var selectedTab: AppTab = .home
    @AppStorage("hasSeenLocationPrompt") private var hasSeenLocationPrompt = false
    @State private var showLocationPrompt = false
    private let ambientData = AmbientDataManager.shared

    var body: some View {
        ZStack {
            if showSplash {
                SplashView {
                    withAnimation(.smooth(duration: 0.55)) {
                        showSplash = false
                    }
                }
                .zIndex(1)
                .transition(.opacity)
            } else {
                mainContent
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
        .task {
            await state.initializeApp()
            await registerForPushIfAuthorized()
            updateLocationPrompt()
            consumeMemoryDeepLink()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            Task { await state.refreshOnForeground() }
        }
        .onChange(of: state.currentCouple?.id) { _, _ in
            updateLocationPrompt()
            consumeMemoryDeepLink()
        }
        .onChange(of: ambientData.authorizationStatus) { _, _ in
            guard ambientData.isLocationAuthorized else { return }
            Task { await state.syncLocationNow() }
        }
        .sheet(isPresented: $showLocationPrompt) {
            LocationPermissionPromptView(
                partnerName: state.partnerDisplayName,
                onAllow: {
                    hasSeenLocationPrompt = true
                    showLocationPrompt = false
                    ambientData.requestLocationAuthorizationFirst()
                },
                onNotNow: {
                    hasSeenLocationPrompt = true
                    showLocationPrompt = false
                }
            )
        }
        .fullScreenCover(isPresented: $showDrawingBoard) {
            LockscreenDrawingBoardView()
                .environment(state)
        }
        .onReceive(NotificationCenter.default.publisher(for: .openDrawingBoard)) { _ in
            if state.currentCouple != nil { showDrawingBoard = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openHome)) { _ in
            selectedTab = .home
        }
        .onReceive(NotificationCenter.default.publisher(for: .openQuestions)) { _ in
            selectedTab = .questions
        }
        .onReceive(NotificationCenter.default.publisher(for: .openMemory)) { _ in
            consumeMemoryDeepLink()
        }
        .onOpenURL { url in
            if url.host == "drawingboard", state.currentCouple != nil {
                showDrawingBoard = true
            }
        }
    }

    @ViewBuilder
    private var mainContent: some View {
        if !hasCompletedOnboarding {
            OnboardingView()
        } else if state.isLoading {
            ProgressView()
        } else if state.currentUser == nil {
            LoginView()
        } else if state.currentCouple == nil && !hasSkippedPairing {
            PairingView()
        } else {
            TabView(selection: $selectedTab) {
                HomeDashboardView()
                    .tag(AppTab.home)
                    .tabItem { Label("Us", systemImage: "heart.fill") }

                MapDashboardView()
                    .tag(AppTab.map)
                    .tabItem { Label("Map", systemImage: "map.fill") }

                DiscoverQuestionsView()
                    .tag(AppTab.questions)
                    .tabItem {
                        Label {
                            Text("Topics")
                        } icon: {
                            Image(uiImage: tabBarIcon(named: "bubble.left.and.bubble.right.fill", pointSize: 18, scale: .medium))
                        }
                    }

                SettingsView()
                    .tag(AppTab.me)
                    .tabItem { Label("Me", systemImage: "person.circle.fill") }
            }
            .tint(.pink)
            .onChange(of: selectedTab, initial: true) { _, tab in
                state.setMapTabActive(tab == .map)
            }
            .background {
                TabBarItemDot(
                    itemIndex: AppTab.map.tabBarIndex,
                    isVisible: state.showsMapTabDot,
                    refreshToken: selectedTab,
                    color: UIColor(.pink)
                )
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
            }
        }
    }

    /// Asks for location once, right after pairing, when the user hasn't decided yet.
    private func updateLocationPrompt() {
        showLocationPrompt = hasCompletedOnboarding
            && state.currentCouple != nil
            && ambientData.authorizationStatus == .notDetermined
            && !hasSeenLocationPrompt
    }

    /// Re-registers for remote notifications on launch when the user granted full or provisional permission.
    private func registerForPushIfAuthorized() async {
        await NotificationAuthorizationManager.registerForRemoteNotifications()
    }

    /// Opens the map tab and the memory from a comment notification, once pairing is in place.
    private func consumeMemoryDeepLink() {
        guard let pending = MemoryDeepLink.pending, state.currentCouple != nil else { return }
        MemoryDeepLink.pending = nil
        selectedTab = .map
        state.pendingMemoryOpen = pending
    }
}

/// Renders a tab bar SF Symbol at a smaller point size for optical balance with compact icons.
private func tabBarIcon(named name: String, pointSize: CGFloat, scale: UIImage.SymbolScale = .medium) -> UIImage {
    UIImage(
        systemName: name,
        withConfiguration: UIImage.SymbolConfiguration(pointSize: pointSize, weight: .medium, scale: scale)
    ) ?? UIImage()
}
