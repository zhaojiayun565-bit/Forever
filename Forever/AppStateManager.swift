import CoreLocation
import Foundation
import Kingfisher
import Observation
import Supabase
import SwiftData
import UIKit
import WidgetKit
import os

/// Coordinate for map focus after saving a memory; explicit `Equatable` for SwiftUI `onChange`.
struct NewlyAddedMemoryCoordinate: Equatable {
    let latitude: Double
    let longitude: Double
}

/// Deep link from a memory-comment push: open this memory, optionally straight to comments.
struct PendingMemoryOpen: Equatable, Sendable {
    let memoryId: UUID
    var showComments: Bool = true
}

/// First memory captured during onboarding; uploaded after Apple Sign-In.
struct PendingOnboardingMemory: Codable, Equatable {
    let imageFileName: String
    let note: String
    let latitude: Double
    let longitude: Double
    let createdAt: Date
}

/// App-wide session, profile, and pairing state.
@MainActor
@Observable
final class AppStateManager {
    let supabase: SupabaseManager

    var currentUser: Profile?
    var currentCouple: Couple?
    var partnerProfile: Profile?
    /// Locally cached profile photo (App Group file); kept in sync after pick/upload.
    var myAvatarImage: UIImage?
    var memories: [CoupleMemory] = []
    /// Partner memories / comments the signed-in user hasn't opened, keyed by memory id.
    var unseenMemoryActivity: [UUID: MemoryUnseenActivity] = [:]
    /// Bumped by each local mark-seen so an older in-flight refresh can't bring a cleared cue back.
    var unseenActivityGeneration = 0
    /// Unseen-activity keys the Map tab dot was last dismissed for (persisted per user and couple).
    var mapTabDismissedActivity: Set<String> = []
    /// User/couple scope `mapTabDismissedActivity` was loaded for.
    var mapTabDismissalScope: String?
    /// True while the Map tab is selected; new activity is dismissed as it arrives.
    var isMapTabActive = false
    /// Set after saving a memory so the map can animate to it; cleared by the map after handling.
    var newlyAddedLocation: NewlyAddedMemoryCoordinate?
    /// Consumed by the map tab after a comment notification is tapped.
    var pendingMemoryOpen: PendingMemoryOpen?
    var isLoading = true
    let realtime: RealtimeListenerRegistry

    init(supabase: SupabaseManager = .shared) {
        self.supabase = supabase
        self.realtime = RealtimeListenerRegistry(supabase: supabase)
    }

    /// Ensures auth, profile (with a random 6-digit code if new), and couple state are loaded.
    func initializeApp() async {
        isLoading = true
        defer { isLoading = false }
        do {
            // 1. Check if user is actually logged in
            if let session = await supabase.getSession() {
                await SubscriptionManager.shared.syncUserID(session.user.id.uuidString)
                // 2. Fetch or create their database profile
                var profile = try await supabase.fetchProfile()
                if profile == nil {
                    Log.app.info("Creating profile for new user")
                    try await Self.createProfileWithRetries(supabase: supabase)
                    profile = try await supabase.fetchProfile()
                }

                currentUser = profile
                try? await supabase.updateTimezone(TimeZone.current.identifier)
                loadMyAvatarFromAppGroup()
                currentCouple = try await supabase.fetchCurrentCouple()
                AmbientDataManager.shared.resetUploadThrottle()
                if currentCouple != nil {
                    // Paired: upload our location now (a cold launch never triggers the
                    // scenePhase `.active` handler), then refresh partner + widgets.
                    startCoupleListeners()
                    await syncAndRefreshWidgets()
                    // Loads before the Map tab is opened so its unseen badge shows at launch.
                    await loadMemories()
                } else {
                    syncMyWidgetDefaults()
                    startCoupleLinkListener()
                }
                await applyOnboardingDraftIfNeeded()
                await SubscriptionManager.shared.refreshSharedPremiumAccess(appState: self)
                await flushPendingDeviceToken()
                Log.app.info("Profile loaded")
            } else {
                await SubscriptionManager.shared.syncUserID(nil)
                // Not logged in. Clear state so LoginView shows.
                await realtime.stopAll()
                currentUser = nil
                currentCouple = nil
                partnerProfile = nil
                myAvatarImage = nil
                clearWidgetData(includePersonalData: true)
                WidgetCenter.shared.reloadAllTimelines()
                Log.app.info("No session; awaiting sign-in")
            }
        } catch {
            Log.app.error("App initialization failed: \(String(describing: error))")
            await realtime.stopAll()
            currentUser = nil
            currentCouple = nil
            partnerProfile = nil
            myAvatarImage = nil
            clearWidgetData(includePersonalData: true)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// Loads the signed-in user's avatar from the App Group cache.
    private func loadMyAvatarFromAppGroup() {
        guard let container = AppGroup.containerURL else { return }
        let fileURL = container.appendingPathComponent(AppGroup.myAvatarFileName)
        guard let data = try? Data(contentsOf: fileURL), let image = UIImage(data: data) else { return }
        myAvatarImage = image
    }

    /// Re-fetches the canonical couple row (e.g. after questions streak updates).
    func refreshCurrentCouple() async {
        if let couple = try? await supabase.fetchCurrentCouple() {
            currentCouple = couple
        }
    }

    /// How the signed-in user sees their partner (nickname override, then partner profile name).
    var partnerDisplayName: String {
        let nickname = currentUser?.partnerNickname?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let nickname, !nickname.isEmpty { return nickname }
        return partnerProfile?.displayName ?? "Partner"
    }

    /// Saves display name, partner nickname, and anniversary; refreshes local state and widgets.
    func updateProfileDetails(name: String, partnerNickname: String?, anniversary: Date) async throws {
        currentUser = try await supabase.updateProfileDetails(
            name: name,
            partnerNickname: partnerNickname,
            anniversary: anniversary
        )
        if let partner = partnerProfile {
            updateWidgetData(partner: partner)
        } else {
            syncMyWidgetDefaults()
        }
    }

    /// Uploads our location (throttled), applies it to `currentUser`,
    /// then fetches the partner's profile and reloads widget data.
    func syncAndRefreshWidgets() async {
        do {
            if let upload = try await AmbientDataManager.shared.syncData() {
                currentUser?.apply(upload)
            }
        } catch {
            Log.location.error("Location sync error: \(String(describing: error))")
        }
        await loadPartnerProfile()
    }

    /// Fetches the partner's profile and updates the widget data
    func loadPartnerProfile() async {
        guard let couple = currentCouple, let myId = currentUser?.id else { return }
        // Determine which ID is the partner
        let partnerId = couple.user1Id == myId ? couple.user2Id : couple.user1Id

        do {
            let partner: Profile = try await supabase.client
                .from("profiles")
                .select()
                .eq("id", value: partnerId)
                .single()
                .execute()
                .value

            self.partnerProfile = partner
            // The server keeps both anniversaries equal, so a partner edit also changed ours.
            if let anniversary = partner.anniversaryDate, anniversary != currentUser?.anniversaryDate {
                currentUser?.anniversaryDate = anniversary
            }
            self.updateWidgetData(partner: partner)
            await syncAvatarImagesToAppGroup()
        } catch {
            Log.app.error("Failed to fetch partner profile: \(String(describing: error))")
        }
    }

    func loadMemories() async {
        guard let user = currentUser else { return }
        do {
            memories = try await supabase.fetchMemories(coupleId: currentCouple?.id, creatorId: user.id)
        } catch {
            Log.app.error("Failed to fetch memories: \(String(describing: error))")
        }
        await refreshUnseenMemoryActivity()
    }

    /// Stages the onboarding first memory locally until the user signs in with Apple.
    func stageOnboardingMemory(image: UIImage, note: String, coordinate: CLLocationCoordinate2D) async throws {
        let data = try await ImageEncoding.jpeg(image, quality: 0.7)
        guard let container = AppGroup.containerURL else {
            throw NSError(
                domain: "OnboardingMemory",
                code: -2,
                userInfo: [NSLocalizedDescriptionKey: "Storage unavailable."]
            )
        }

        let fileName = AppGroup.pendingOnboardingMemoryFileName
        let fileURL = container.appendingPathComponent(fileName)
        try data.write(to: fileURL, options: .atomic)

        let pending = PendingOnboardingMemory(
            imageFileName: fileName,
            note: note,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            createdAt: Date()
        )
        persistPendingOnboardingMemory(pending)
    }

    /// Whether a staged onboarding memory is waiting in the App Group.
    var hasPendingOnboardingMemory: Bool {
        loadPendingOnboardingMemory() != nil
    }

    /// Uploads a staged onboarding memory from App Group storage after authentication.
    @discardableResult
    func flushPendingOnboardingMemory() async -> Bool {
        guard let pending = loadPendingOnboardingMemory(), currentUser != nil else { return false }
        guard let image = loadPendingOnboardingImage(pending) else {
            clearPendingOnboardingMemory()
            return false
        }

        let coordinate = CLLocationCoordinate2D(latitude: pending.latitude, longitude: pending.longitude)
        do {
            try await saveMemory(
                images: [image],
                note: pending.note,
                coordinate: coordinate,
                date: pending.createdAt
            )
            clearPendingOnboardingMemory()
            return true
        } catch {
            Log.app.error("Flush onboarding memory error: \(String(describing: error))")
            return false
        }
    }

    /// Uploads onboarding answers captured before sign-in (names, anniversary, first memory).
    /// Each part is cleared only after it saves, so failures retry on the next launch / sign-in.
    func applyOnboardingDraftIfNeeded() async {
        guard let user = currentUser else { return }

        let draft = OnboardingFlowStorage.loadDraft()
        if draft.hasProfileDetails, let anniversary = draft.anniversary ?? user.anniversaryDate {
            let name = draft.trimmedMyName.isEmpty ? (user.displayName ?? "") : draft.trimmedMyName
            let nickname = draft.trimmedPartnerName.isEmpty ? user.partnerNickname : draft.trimmedPartnerName
            do {
                try await updateProfileDetails(name: name, partnerNickname: nickname, anniversary: anniversary)
                OnboardingFlowStorage.clearDraft()
            } catch {
                Log.app.error("Apply onboarding draft error: \(String(describing: error))")
            }
        }

        if hasPendingOnboardingMemory {
            await flushPendingOnboardingMemory()
        }
    }

    /// Uploads images and inserts a memory row (solo or coupled).
    func saveMemory(
        images: [UIImage],
        note: String,
        coordinate: CLLocationCoordinate2D,
        date: Date = Date()
    ) async throws {
        guard let creatorId = currentUser?.id else {
            throw NSError(
                domain: "Memory",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Authentication error. Please log in again."]
            )
        }

        let coupleIdForMemory = currentCouple?.id
        let uploadedUrls = try await withThrowingTaskGroup(of: URL.self) { group in
            for image in images {
                group.addTask {
                    let data = try await ImageEncoding.jpeg(image, quality: 0.7)
                    return try await self.supabase.uploadMemoryImage(
                        data: data,
                        coupleId: coupleIdForMemory,
                        creatorId: creatorId
                    )
                }
            }

            var urls: [URL] = []
            for try await url in group {
                urls.append(url)
            }
            return urls
        }

        guard !uploadedUrls.isEmpty else {
            throw NSError(
                domain: "Memory",
                code: -2,
                userInfo: [NSLocalizedDescriptionKey: "Failed to process images. Please try again."]
            )
        }

        try await supabase.insertMemory(
            coupleId: coupleIdForMemory,
            creatorId: creatorId,
            imageUrls: uploadedUrls,
            lat: coordinate.latitude,
            lng: coordinate.longitude,
            date: date,
            note: note
        )
        await loadMemories()
        newlyAddedLocation = NewlyAddedMemoryCoordinate(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )
    }

    private func persistPendingOnboardingMemory(_ pending: PendingOnboardingMemory) {
        guard let defaults = AppGroup.defaults,
              let data = try? JSONEncoder().encode(pending) else { return }
        defaults.set(data, forKey: AppGroup.pendingOnboardingMemoryMetadataKey)
    }

    private func loadPendingOnboardingMemory() -> PendingOnboardingMemory? {
        guard let defaults = AppGroup.defaults,
              let data = defaults.data(forKey: AppGroup.pendingOnboardingMemoryMetadataKey) else { return nil }
        return try? JSONDecoder().decode(PendingOnboardingMemory.self, from: data)
    }

    private func loadPendingOnboardingImage(_ pending: PendingOnboardingMemory) -> UIImage? {
        guard let container = AppGroup.containerURL else {
            return nil
        }
        let fileURL = container.appendingPathComponent(pending.imageFileName)
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return UIImage(data: data)
    }

    private func clearPendingOnboardingMemory() {
        if let defaults = AppGroup.defaults {
            defaults.removeObject(forKey: AppGroup.pendingOnboardingMemoryMetadataKey)
        }
        if let container = AppGroup.containerURL {
            let fileURL = container.appendingPathComponent(AppGroup.pendingOnboardingMemoryFileName)
            try? FileManager.default.removeItem(at: fileURL)
        }
    }

    /// Pushes partner + self fields to the App Group and reloads only the widgets whose data changed.
    private func updateWidgetData(partner: Profile) {
        guard var writer = WidgetDefaultsWriter() else { return }

        let myCoordinate = currentUser?.coordinate
        let partnerCoordinate = partner.coordinate
        writer.setCoordinate(myCoordinate, latitudeKey: WidgetDefaultsKey.myLatitude, longitudeKey: WidgetDefaultsKey.myLongitude)
        writer.setCoordinate(partnerCoordinate, latitudeKey: WidgetDefaultsKey.partnerLatitude, longitudeKey: WidgetDefaultsKey.partnerLongitude)
        writer.set(
            partner.locationUpdatedAt?.timeIntervalSince1970,
            forKey: WidgetDefaultsKey.partnerLocationUpdatedAt,
            affects: WidgetKind.distance
        )
        writer.set(
            currentUser?.locationUpdatedAt?.timeIntervalSince1970,
            forKey: WidgetDefaultsKey.myLocationUpdatedAt,
            affects: WidgetKind.distance
        )
        writer.set(
            UserDefaults.standard.string(forKey: WidgetDefaultsKey.distanceUnit) ?? "mi",
            forKey: WidgetDefaultsKey.distanceUnit,
            affects: WidgetKind.distance
        )

        writer.set(partner.latestNoteUrl, forKey: WidgetDefaultsKey.partnerNoteUrl, affects: [WidgetKind.drawing])
        writer.set(partnerDisplayName, forKey: WidgetDefaultsKey.partnerName, affects: WidgetKind.all)
        writer.set(partner.latestMessage, forKey: WidgetDefaultsKey.partnerMessage, affects: [WidgetKind.lockScreenMessage, WidgetKind.distanceHome])
        writer.set(currentUser?.latestMessage, forKey: WidgetDefaultsKey.myMessage, affects: [WidgetKind.distanceHome])
        writer.set(
            (currentUser?.anniversaryDate ?? partner.anniversaryDate)?.timeIntervalSince1970,
            forKey: WidgetDefaultsKey.anniversaryDate,
            affects: [WidgetKind.daysTogether]
        )
        writer.set(partner.avatarUrl, forKey: WidgetDefaultsKey.partnerAvatarUrl, affects: [WidgetKind.distanceHome, WidgetKind.daysTogether])
        writeMyWidgetFields(into: &writer)
        writer.reload()
    }

    /// Persists the signed-in user's name, avatar, and anniversary to widget defaults when unpaired.
    private func syncMyWidgetDefaults() {
        guard var writer = WidgetDefaultsWriter() else { return }
        writeMyWidgetFields(into: &writer)
        if let date = currentUser?.anniversaryDate {
            writer.set(date.timeIntervalSince1970, forKey: WidgetDefaultsKey.anniversaryDate, affects: [WidgetKind.daysTogether])
        }
        writer.reload()
    }

    /// Writes fields owned by the signed-in user (name, avatar URL).
    private func writeMyWidgetFields(into writer: inout WidgetDefaultsWriter) {
        if let myName = currentUser?.displayName {
            writer.set(myName, forKey: WidgetDefaultsKey.myName, affects: WidgetKind.all)
        }
        writer.set(currentUser?.avatarUrl, forKey: WidgetDefaultsKey.myAvatarUrl, affects: [WidgetKind.distanceHome, WidgetKind.daysTogether])
    }

    /// Downloads avatar images into the App Group (only when the URL changed) so widgets render them offline.
    func syncAvatarImagesToAppGroup() async {
        guard let container = AppGroup.containerURL,
              var writer = WidgetDefaultsWriter() else { return }

        let avatars: [(url: String?, fileName: String, cacheKey: String)] = [
            (currentUser?.avatarUrl, AppGroup.myAvatarFileName, WidgetDefaultsKey.myAvatarCachedUrl),
            (partnerProfile?.avatarUrl, AppGroup.partnerAvatarFileName, WidgetDefaultsKey.partnerAvatarCachedUrl)
        ]
        for avatar in avatars {
            let fileURL = container.appendingPathComponent(avatar.fileName)
            guard let urlString = avatar.url, let url = URL(string: urlString) else { continue }
            let isCached = writer.defaults.string(forKey: avatar.cacheKey) == urlString
                && FileManager.default.fileExists(atPath: fileURL.path)
            guard !isCached, let data = try? await URLSession.shared.data(from: url).0 else { continue }
            try? data.write(to: fileURL, options: .atomic)
            writer.set(urlString, forKey: avatar.cacheKey, affects: [WidgetKind.distanceHome, WidgetKind.daysTogether])
        }
        writer.reload()
    }

    /// Saves a freshly picked avatar locally and uploads it to Supabase.
    func uploadProfileAvatar(_ image: UIImage) async throws {
        let data = try await ImageEncoding.jpeg(image, quality: 0.85, maxDimension: 512)

        myAvatarImage = image
        if let container = AppGroup.containerURL {
            try data.write(to: container.appendingPathComponent(AppGroup.myAvatarFileName), options: .atomic)
        }

        if let urlString = currentUser?.avatarUrl, let url = URL(string: urlString) {
            try? await ImageCache.default.removeImage(forKey: url.absoluteString)
        }

        let updated = try await supabase.uploadProfileAvatar(data)
        currentUser = updated
        if let urlString = updated.avatarUrl, let url = URL(string: urlString) {
            try? await ImageCache.default.removeImage(forKey: url.absoluteString)
        }
        if let partner = partnerProfile {
            updateWidgetData(partner: partner)
        }
        markAvatarWidgetsChanged(cachedURL: currentUser?.avatarUrl)
    }

    /// Records the avatar URL now cached on disk and reloads widgets that show avatars.
    private func markAvatarWidgetsChanged(cachedURL: String?) {
        guard var writer = WidgetDefaultsWriter() else { return }
        writer.set(cachedURL, forKey: WidgetDefaultsKey.myAvatarCachedUrl, affects: [])
        writer.markChanged([WidgetKind.distanceHome, WidgetKind.daysTogether])
        writer.reload()
    }

    /// Clears the signed-in user's avatar locally and in Supabase.
    func removeProfileAvatar() async throws {
        if let urlString = currentUser?.avatarUrl, let url = URL(string: urlString) {
            try? await ImageCache.default.removeImage(forKey: url.absoluteString)
        }

        currentUser = try await supabase.removeProfileAvatar()

        myAvatarImage = nil
        if let container = AppGroup.containerURL {
            try? FileManager.default.removeItem(at: container.appendingPathComponent(AppGroup.myAvatarFileName))
        }

        if let partner = partnerProfile {
            updateWidgetData(partner: partner)
        }
        markAvatarWidgetsChanged(cachedURL: nil)
    }

    /// After the user enters a partner code, links accounts and refreshes `currentCouple`.
    func linkWithPartner(code: String) async throws {
        let newlyFetchedCouple = try await supabase.linkPartner(code: code)
        guard let user = currentUser else { return }
        try await supabase.attachSoloMemoriesToCouple(coupleId: newlyFetchedCouple.id, creatorId: user.id)
        await didPair(with: newlyFetchedCouple)
    }

    /// Shared setup once a couple exists (we entered a code, or the partner entered ours).
    func didPair(with couple: Couple) async {
        currentCouple = couple
        startCoupleListeners()
        AmbientDataManager.shared.resetUploadThrottle()
        await syncAndRefreshWidgets()
        await loadMemories()
        await SubscriptionManager.shared.refreshSharedPremiumAccess(appState: self)
    }

    /// Tears down the couple server-side, then clears local + widget state.
    func unpair() async {
        guard currentCouple != nil else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            // Atomically delete the couple, its memories, and drawings server-side first.
            try await supabase.unpairCouple()

            await resetCoupleState()
        } catch {
            Log.app.error("Failed to unpair: \(String(describing: error))")
        }
    }

    /// Clears every local trace of a deleted account and routes back to the start of onboarding.
    func handleAccountDeleted() async {
        if let cachedTexts = try? SharedDatabase.context.fetch(FetchDescriptor<CherishedText>()) {
            cachedTexts.forEach { SharedDatabase.context.delete($0) }
            try? SharedDatabase.context.save()
        }

        let localFlags = ["hasCompletedOnboarding", "hasSkippedPairing"] + OnboardingFlowStorage.allKeys
        localFlags.forEach { UserDefaults.standard.removeObject(forKey: $0) }
        clearPendingOnboardingMemory()

        memories.removeAll()
        await initializeApp()
    }

    /// Wipes partner-derived values from the App Group so widgets can't show stale data after unpairing.
    func clearPartnerWidgetData() {
        clearWidgetData(includePersonalData: false)
    }

    /// Clears cached widget data; optionally removes the signed-in user's cached location too.
    private func clearWidgetData(includePersonalData: Bool) {
        guard let defaults = AppGroup.defaults else { return }
        let partnerKeys = [
            "partnerBattery",
            WidgetDefaultsKey.partnerDistance,
            WidgetDefaultsKey.partnerLatitude,
            WidgetDefaultsKey.partnerLongitude,
            WidgetDefaultsKey.partnerLocationUpdatedAt,
            WidgetDefaultsKey.partnerNoteUrl,
            WidgetDefaultsKey.partnerName,
            WidgetDefaultsKey.partnerMessage,
            WidgetDefaultsKey.myMessage,
            WidgetDefaultsKey.partnerAvatarUrl,
            WidgetDefaultsKey.partnerAvatarCachedUrl,
            WidgetDefaultsKey.anniversaryDate
        ]
        partnerKeys.forEach { defaults.removeObject(forKey: $0) }

        if includePersonalData {
            let personalKeys = [
                WidgetDefaultsKey.myLatitude,
                WidgetDefaultsKey.myLongitude,
                WidgetDefaultsKey.myLocationUpdatedAt,
                WidgetDefaultsKey.myName,
                WidgetDefaultsKey.myMessage,
                WidgetDefaultsKey.myAvatarUrl,
                WidgetDefaultsKey.myAvatarCachedUrl
            ]
            personalKeys.forEach { defaults.removeObject(forKey: $0) }
        }

        if let container = AppGroup.containerURL {
            try? FileManager.default.removeItem(at: container.appendingPathComponent(AppGroup.partnerAvatarFileName))
            if includePersonalData {
                try? FileManager.default.removeItem(at: container.appendingPathComponent(AppGroup.myAvatarFileName))
            }
        }
    }

    /// Attaches a device token cached before sign-in to the now-authenticated user.
    private func flushPendingDeviceToken() async {
        guard let defaults = AppGroup.defaults,
              let token = defaults.string(forKey: AppGroup.pendingDeviceTokenKey)
        else { return }
        try? await supabase.updateDeviceToken(token)
    }

    private static func randomSixDigitCode() -> String {
        String(format: "%06d", Int.random(in: 0 ... 999_999))
    }

    /// Retries on unique `pairing_code` collisions.
    private static func createProfileWithRetries(supabase: SupabaseManager) async throws {
        for _ in 0 ..< 10 {
            do {
                try await supabase.createProfile(code: randomSixDigitCode())
                return
            } catch {
                continue
            }
        }
        try await supabase.createProfile(code: randomSixDigitCode())
    }
}
