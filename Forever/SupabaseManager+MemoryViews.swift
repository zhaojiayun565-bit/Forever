import Foundation
import Supabase

// Per-user seen state for shared map memories (`memory_views`).
extension SupabaseManager {
    /// Shared memories with a partner memory or comment the signed-in user hasn't opened yet.
    func fetchUnseenMemoryActivity() async throws -> [MemoryUnseenActivity] {
        try await client
            .rpc("unseen_memory_activity")
            .execute()
            .value
    }

    /// Records (server time) that the signed-in user opened `memoryId`, clearing its cues.
    func markMemorySeen(memoryId: UUID) async throws {
        try await client
            .rpc("mark_memory_seen", params: MarkMemorySeenParams(p_memory_id: memoryId))
            .execute()
    }
}

private nonisolated struct MarkMemorySeenParams: Encodable, Sendable {
    let p_memory_id: UUID
}
