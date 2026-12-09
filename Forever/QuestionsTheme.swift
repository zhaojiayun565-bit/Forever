import SwiftUI

/// Shared design tokens for the Questions feature.
enum QuestionsTheme {
    static let accent = Color(red: 1, green: 45.0 / 255.0, blue: 85.0 / 255.0) // #FF2D55
    static let dailyUnlockMessage = "🔒 A new question unlocks daily"
    static let cardBackground = Color(red: 250.0 / 255.0, green: 250.0 / 255.0, blue: 250.0 / 255.0)

    /// Card fill that adapts to dark mode.
    static func cardFill(colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(UIColor.secondarySystemGroupedBackground)
            : cardBackground
    }
}

/// Answer-to-reveal state for a single question, from the current user's point of view.
nonisolated enum AnswerRevealState: Equatable, Sendable {
    /// Neither partner has answered.
    case unanswered
    /// The partner answered; the current user still needs to.
    case partnerAnswered
    /// The current user answered; waiting on the partner.
    case waiting
    case revealed

    /// Whether the current user can still submit an answer.
    var awaitsMyAnswer: Bool {
        self == .unanswered || self == .partnerAnswered
    }
}

/// Picks the same daily question for both partners.
enum DailyQuestionSelector {
    /// Returns the current daily question: the oldest unanswered one, or falls back to rotation if all are answered.
    /// - Parameters:
    ///   - pool: All daily questions.
    ///   - answeredQuestionIds: Question IDs where both partners have answered (revealed).
    ///   - coupleId: The couple's ID (used for deterministic fallback rotation).
    ///   - date: Current date (used for deterministic fallback rotation).
    static func currentQuestion(
        from pool: [Question],
        answeredQuestionIds: Set<UUID>,
        coupleId: UUID,
        date: Date = .now
    ) -> Question? {
        guard !pool.isEmpty else { return nil }
        let sorted = pool.sorted { $0.id.uuidString < $1.id.uuidString }

        // Pick the first (oldest by stable sort) unanswered question.
        if let unanswered = sorted.first(where: { !answeredQuestionIds.contains($0.id) }) {
            return unanswered
        }

        // All questions answered — rotate through the pool deterministically by date.
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        let dateKey = formatter.string(from: date)
        let seed = coupleId.uuidString.lowercased() + dateKey
        let index = Int(stableHash(seed) % UInt64(sorted.count))
        return sorted[index]
    }

    /// Legacy selector that rotates daily regardless of answer state (used by category pacing).
    static func todaysQuestion(
        from pool: [Question],
        coupleId: UUID,
        date: Date = .now
    ) -> Question? {
        guard !pool.isEmpty else { return nil }
        let sorted = pool.sorted { $0.id.uuidString < $1.id.uuidString }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        let dateKey = formatter.string(from: date)
        let seed = coupleId.uuidString.lowercased() + dateKey
        let index = Int(stableHash(seed) % UInt64(sorted.count))
        return sorted[index]
    }

    private static func stableHash(_ string: String) -> UInt64 {
        var hash: UInt64 = 5381
        for byte in string.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return hash
    }
}
