import Foundation
import os

/// Unseen-update cues on the shared map: partner memories and comments the user hasn't opened.
extension AppStateManager {
    /// What's unseen on `memory` for the signed-in user, if anything.
    func unseenActivity(for memory: CoupleMemory) -> MemoryUnseenActivity? {
        unseenMemoryActivity[memory.id]
    }

    /// Drives the Map tab badge; only memories currently on the map count.
    var hasUnseenMemoryActivity: Bool {
        memories.contains { unseenMemoryActivity[$0.id] != nil }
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
