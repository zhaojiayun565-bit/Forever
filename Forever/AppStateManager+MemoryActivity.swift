import Foundation
import os

/// Unseen-update cues on the shared map: partner memories and comments the user hasn't opened.
extension AppStateManager {
    /// What's unseen on `memory` for the signed-in user, if anything.
    func unseenActivity(for memory: CoupleMemory) -> MemoryUnseenActivity? {
        unseenMemoryActivity[memory.id]
    }

    /// Map tab dot: unseen activity on the map (only memories currently on it count) that arrived
    /// after the dot was last dismissed.
    /// Opening the Map tab dismisses it; per-memory cues stay until each memory is opened.
    var showsMapTabDot: Bool {
        guard !isMapTabActive else { return false }
        return memories.contains { memory in
            guard let activity = unseenMemoryActivity[memory.id] else { return false }
            return Self.dismissalKeys(for: activity).contains { !mapTabDismissedActivity.contains($0) }
        }
    }

    /// Call when the Map tab is selected or deselected (including launching straight onto it).
    func setMapTabActive(_ isActive: Bool) {
        isMapTabActive = isActive
        if isActive { dismissMapTabDot() }
    }

    /// Records everything currently unseen as dismissed, so only newer activity brings the dot back.
    private func dismissMapTabDot() {
        loadMapTabDismissalsIfNeeded()
        let keys = Set(unseenMemoryActivity.values.flatMap(Self.dismissalKeys(for:)))
        guard keys != mapTabDismissedActivity else { return }
        mapTabDismissedActivity = keys
        saveMapTabDismissals()
    }

    /// After a fetch: dismisses new arrivals while the Map tab is open, otherwise forgets keys for
    /// activity that's gone (opened memories) so the stored set stays small.
    private func reconcileMapTabDismissals() {
        loadMapTabDismissalsIfNeeded()
        if isMapTabActive {
            dismissMapTabDot()
            return
        }
        let current = Set(unseenMemoryActivity.values.flatMap(Self.dismissalKeys(for:)))
        let kept = mapTabDismissedActivity.intersection(current)
        guard kept != mapTabDismissedActivity else { return }
        mapTabDismissedActivity = kept
        saveMapTabDismissals()
    }

    /// One key per piece of unseen activity: a new memory by id, new comments by id plus the newest
    /// comment time, so a later comment on an already-dismissed memory is new again.
    private static func dismissalKeys(for activity: MemoryUnseenActivity) -> [String] {
        var keys: [String] = []
        if activity.isNew { keys.append("new:\(activity.memoryId.uuidString)") }
        if activity.hasNewComment {
            let stamp = activity.latestCommentAt.map { String($0.timeIntervalSince1970) } ?? "-"
            keys.append("comment:\(activity.memoryId.uuidString):\(stamp)")
        }
        return keys
    }

    private var mapTabDismissalDefaultsKey: String? {
        guard let userId = currentUser?.id, let coupleId = currentCouple?.id else { return nil }
        return "mapTabDismissedActivity.\(userId.uuidString).\(coupleId.uuidString)"
    }

    /// Loads the stored dismissals when the signed-in user or couple changes.
    private func loadMapTabDismissalsIfNeeded() {
        let key = mapTabDismissalDefaultsKey
        guard key != mapTabDismissalScope else { return }
        mapTabDismissalScope = key
        mapTabDismissedActivity = key.map { Set(UserDefaults.standard.stringArray(forKey: $0) ?? []) } ?? []
    }

    private func saveMapTabDismissals() {
        guard let key = mapTabDismissalScope else { return }
        UserDefaults.standard.set(mapTabDismissedActivity.sorted(), forKey: key)
    }

    /// Refetches the signed-in user's unseen cues from the server.
    func refreshUnseenMemoryActivity() async {
        guard currentCouple != nil else {
            unseenMemoryActivity = [:]
            return
        }
        let generation = unseenActivityGeneration
        do {
            let rows = try await supabase.fetchUnseenMemoryActivity()
            guard generation == unseenActivityGeneration else { return }
            unseenMemoryActivity = Dictionary(rows.map { ($0.memoryId, $0) }, uniquingKeysWith: { first, _ in first })
            reconcileMapTabDismissals()
        } catch {
            Log.data.error("Failed to fetch unseen memory activity: \(String(describing: error))")
        }
    }

    /// Clears `memory`'s cue right away and records the view server-side.
    func markMemorySeen(_ memory: CoupleMemory) async {
        guard memory.coupleId != nil, currentCouple != nil else { return }
        unseenActivityGeneration += 1
        unseenMemoryActivity[memory.id] = nil
        do {
            try await supabase.markMemorySeen(memoryId: memory.id)
        } catch {
            Log.data.error("Failed to mark memory seen: \(String(describing: error))")
        }
        // Picks up anything that arrived meanwhile (or restores the cue if the write failed).
        await refreshUnseenMemoryActivity()
    }
}
