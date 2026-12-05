import Foundation
import Observation
import os

/// Loads question categories for the Discover tab.
@MainActor
@Observable
final class DiscoverQuestionsViewModel {
    private let supabase: SupabaseManager

    var categories: [QuestionCategory] = []
    var questionCounts: [UUID: Int] = [:]
    var answeredCounts: [UUID: Int] = [:]
    var streakCount = 0
    var isLoading = false
    var hasAnsweredAnyCategoryQuestionToday = false

    private var coupleId: UUID?
    private var questionsById: [UUID: Question] = [:]
    private var realtimeObserverToken: UUID?

    init(supabase: SupabaseManager = .shared) {
        self.supabase = supabase
    }

    /// Detaches from the shared couple-answers realtime hub.
    func stopRealtime() async {
        await supabase.stopObservingCoupleAnswerChanges(token: realtimeObserverToken)
        realtimeObserverToken = nil
    }

    /// Fetches categories and per-category question/answer counts.
    func load(couple: Couple?, currentUserId: UUID?) async {
        await stopRealtime()

        guard let couple else {
            categories = []
            questionCounts = [:]
            answeredCounts = [:]
            streakCount = 0
            hasAnsweredAnyCategoryQuestionToday = false
            coupleId = nil
            questionsById = [:]
            return
        }

        coupleId = couple.id
        isLoading = true
        defer { isLoading = false }

        do {
            categories = try await supabase.fetchQuestionCategories()
            streakCount = couple.questionsStreakCount

            let pacingInputs = try await supabase.fetchCategoryPacingInputs(coupleId: couple.id)
            questionsById = Dictionary(uniqueKeysWithValues: pacingInputs.questions.map { ($0.id, $0) })
            hasAnsweredAnyCategoryQuestionToday = CategoryQuestionPacing.hasAnsweredAnyCategoryQuestionToday(
                answers: pacingInputs.answers,
                questionsById: questionsById
            )

            var counts: [UUID: Int] = [:]
            var answered: [UUID: Int] = [:]

            for category in categories {
                let questions = try await supabase.fetchQuestions(categoryId: category.id)
                counts[category.id] = questions.count
                let questionIds = Set(questions.map(\.id))
                let revealed = pacingInputs.answers.filter {
                    questionIds.contains($0.questionId) && $0.isRevealed
                }.count
                answered[category.id] = revealed
            }

            questionCounts = counts
            answeredCounts = answered
            await startRealtime(coupleId: couple.id)
        } catch {
            Log.data.error("Failed to load question categories: \(String(describing: error))")
        }
    }

    private func startRealtime(coupleId: UUID) async {
        realtimeObserverToken = await supabase.observeCoupleAnswerChanges(coupleId: coupleId) { [weak self] in
            await self?.refreshPacing()
        }
    }

    private func refreshPacing() async {
        guard let coupleId else { return }
        do {
            let pacingInputs = try await supabase.fetchCategoryPacingInputs(coupleId: coupleId)
            questionsById = Dictionary(uniqueKeysWithValues: pacingInputs.questions.map { ($0.id, $0) })
            hasAnsweredAnyCategoryQuestionToday = CategoryQuestionPacing.hasAnsweredAnyCategoryQuestionToday(
                answers: pacingInputs.answers,
                questionsById: questionsById
            )

            var answered: [UUID: Int] = [:]
            for category in categories {
                let questions = try await supabase.fetchQuestions(categoryId: category.id)
                let questionIds = Set(questions.map(\.id))
                let revealed = pacingInputs.answers.filter {
                    questionIds.contains($0.questionId) && $0.isRevealed
                }.count
                answered[category.id] = revealed
            }
            answeredCounts = answered
        } catch {
            Log.data.error("Failed to refresh category pacing: \(String(describing: error))")
        }
    }
}

/// Loads questions and answers for a single category.
/// For Daily Spark, uses the same sticky selector as the Us tab to ensure consistency.
@MainActor
@Observable
final class CategoryQuestionsViewModel {
    private let supabase: SupabaseManager

    let category: QuestionCategory
    private(set) var questions: [Question] = []
    private(set) var answers: [UUID: CoupleAnswer] = [:]
    var isLoading = false
    var hasAnsweredAnyCategoryQuestionToday = false

    /// The current daily question using the sticky selector (matches Us tab).
    private(set) var currentDailyQuestion: Question?

    private var coupleId: UUID?
    private var currentUserId: UUID?
    private var questionsById: [UUID: Question] = [:]
    private var realtimeObserverToken: UUID?

    /// Precomputed display list to avoid O(n²) on every access.
    private(set) var displayQuestions: [Question] = []

    /// Precomputed set of revealed question IDs for O(1) lookups.
    private var revealedQuestionIds: Set<UUID> = []

    init(category: QuestionCategory, supabase: SupabaseManager = .shared) {
        self.category = category
        self.supabase = supabase
    }

    private var isDailySpark: Bool {
        category.title == CategoryQuestionPacing.dailySparkCategoryTitle
    }

    var isGloballyLocked: Bool { hasAnsweredAnyCategoryQuestionToday }

    /// Whether the couple has any answer progress on this question.
    func hasProgress(for questionId: UUID) -> Bool {
        guard let answer = answers[questionId] else { return false }
        return answer.partnerAAnsweredAt != nil || answer.partnerBAnsweredAt != nil
    }

    /// Detaches from the shared couple-answers realtime hub.
    func stopRealtime() async {
        await supabase.stopObservingCoupleAnswerChanges(token: realtimeObserverToken)
        realtimeObserverToken = nil
    }

    #if DEBUG
    /// Seeds in-memory questions and answers for screenshot mode (no network).
    func seedForScreenshots(coupleId: UUID, currentUserId: UUID, questions: [Question], answers: [CoupleAnswer]) {
        self.coupleId = coupleId
        self.currentUserId = currentUserId
        self.questions = questions
        self.answers = Dictionary(uniqueKeysWithValues: answers.map { ($0.questionId, $0) })
    }
    #endif

    /// Fetches questions and answer rows for the category.
    func load(couple: Couple?, currentUserId: UUID?) async {
        await stopRealtime()

        guard let couple, let currentUserId else {
            questions = []
            answers = [:]
            displayQuestions = []
            hasAnsweredAnyCategoryQuestionToday = false
            currentDailyQuestion = nil
            return
        }

        coupleId = couple.id
        self.currentUserId = currentUserId
        isLoading = true
        defer { isLoading = false }

        do {
            // Fetch questions and pacing data in parallel.
            async let questionsTask = supabase.fetchQuestions(categoryId: category.id)
            async let pacingTask = supabase.fetchCategoryPacingInputs(coupleId: couple.id)

            questions = try await questionsTask
            let pacingInputs = try await pacingTask

            questionsById = Dictionary(uniqueKeysWithValues: pacingInputs.questions.map { ($0.id, $0) })
            hasAnsweredAnyCategoryQuestionToday = CategoryQuestionPacing.hasAnsweredAnyCategoryQuestionToday(
                answers: pacingInputs.answers,
                questionsById: questionsById
            )

            // Build answers dictionary for this category's questions.
            let questionIds = Set(questions.map(\.id))
            answers = Dictionary(
                uniqueKeysWithValues: pacingInputs.answers
                    .filter { questionIds.contains($0.questionId) }
                    .map { ($0.questionId, $0) }
            )

            // Precompute revealed IDs for fast lookups.
            revealedQuestionIds = Set(answers.filter { $0.value.isRevealed }.map { $0.key })

            if isDailySpark {
                // Use the same sticky selector as the Us tab for consistency.
                currentDailyQuestion = DailyQuestionSelector.currentQuestion(
                    from: questions,
                    answeredQuestionIds: revealedQuestionIds,
                    coupleId: couple.id
                )
                // For Daily Spark, only show the current question and answered ones.
                // This avoids building 365+ views and matches the intended UX.
                computeDailySparkDisplayList()
            } else {
                currentDailyQuestion = nil
                computeRegularDisplayList()
            }

            await startRealtime(coupleId: couple.id)
        } catch {
            Log.data.error("Failed to load category questions: \(String(describing: error))")
        }
    }

    func revealState(for questionId: UUID) -> AnswerRevealState {
        guard let currentUserId else { return .unanswered }
        guard let answer = answers[questionId] else { return .unanswered }
        if answer.isRevealed { return .revealed }
        if answer.hasAnswered(userId: currentUserId) { return .waiting }
        return .unanswered
    }

    /// Whether a question row should be blurred and untappable.
    func isQuestionLocked(_ question: Question) -> Bool {
        if isDailySpark {
            // For Daily Spark, only the current question is unlocked.
            // All others are either revealed (tappable to review) or hidden.
            if hasProgress(for: question.id) { return false }
            return question.id != currentDailyQuestion?.id
        }

        // For regular categories, use the existing pacing logic.
        let sorted = CategoryQuestionPacing.sortedQuestions(questions)
        return CategoryQuestionPacing.isQuestionLocked(
            question: question,
            sortedQuestions: sorted,
            answers: answers,
            hasAnsweredAnyCategoryQuestionToday: hasAnsweredAnyCategoryQuestionToday,
            todaysDailyQuestionId: nil,
            categoryTitle: category.title
        )
    }

    /// Submits an answer and updates local state.
    func submitAnswer(questionId: UUID, text: String) async -> Bool {
        do {
            let updated = try await supabase.submitQuestionAnswer(
                questionId: questionId,
                response: text
            )
            answers[questionId] = updated
            if updated.isRevealed {
                revealedQuestionIds.insert(questionId)
            }
            await refreshAnswers()
            return true
        } catch {
            Log.data.error("Failed to submit category answer: \(String(describing: error))")
            return false
        }
    }

    private func startRealtime(coupleId: UUID) async {
        realtimeObserverToken = await supabase.observeCoupleAnswerChanges(coupleId: coupleId) { [weak self] in
            await self?.refreshAnswers()
        }
    }

    private func refreshAnswers() async {
        guard let coupleId else { return }
        do {
            let pacingInputs = try await supabase.fetchCategoryPacingInputs(coupleId: coupleId)
            questionsById = Dictionary(uniqueKeysWithValues: pacingInputs.questions.map { ($0.id, $0) })
            hasAnsweredAnyCategoryQuestionToday = CategoryQuestionPacing.hasAnsweredAnyCategoryQuestionToday(
                answers: pacingInputs.answers,
                questionsById: questionsById
            )

            let questionIds = Set(questions.map(\.id))
            answers = Dictionary(
                uniqueKeysWithValues: pacingInputs.answers
                    .filter { questionIds.contains($0.questionId) }
                    .map { ($0.questionId, $0) }
            )

            revealedQuestionIds = Set(answers.filter { $0.value.isRevealed }.map { $0.key })

            if isDailySpark {
                currentDailyQuestion = DailyQuestionSelector.currentQuestion(
                    from: questions,
                    answeredQuestionIds: revealedQuestionIds,
                    coupleId: coupleId
                )
                computeDailySparkDisplayList()
            } else {
                computeRegularDisplayList()
            }
        } catch {
            Log.data.error("Failed to refresh category answers: \(String(describing: error))")
        }
    }

    /// For Daily Spark: show only current question + answered ones (not 365 locked rows).
    private func computeDailySparkDisplayList() {
        var result: [Question] = []

        // Current question first (if not already revealed).
        if let current = currentDailyQuestion, !revealedQuestionIds.contains(current.id) {
            result.append(current)
        }

        // Then all revealed questions, sorted by stable ID order.
        let revealed = questions
            .filter { revealedQuestionIds.contains($0.id) }
            .sorted { $0.id.uuidString < $1.id.uuidString }
        result.append(contentsOf: revealed)

        displayQuestions = result
    }

    /// For regular categories: use the existing display ordering logic.
    private func computeRegularDisplayList() {
        displayQuestions = CategoryQuestionPacing.displayOrderedQuestions(
            questions,
            isLocked: { isQuestionLocked($0) },
            hasProgress: { hasProgress(for: $0.id) }
        )
    }
}
