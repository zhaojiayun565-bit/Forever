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
/// Daily Spark uses the same sticky selector as the Us tab and only surfaces today's + answered questions.
@MainActor
@Observable
final class CategoryQuestionsViewModel {
    private let supabase: SupabaseManager

    let category: QuestionCategory
    private(set) var questions: [Question] = []
    private(set) var answers: [UUID: CoupleAnswer] = [:]
    var isLoading = false
    var hasAnsweredAnyCategoryQuestionToday = false

    /// Daily Spark only: today's sticky question (matches the Us tab).
    private(set) var currentDailyQuestion: Question?
    /// Daily Spark only: revealed questions other than today's, in stable order.
    private(set) var answeredDailyQuestions: [Question] = []
    /// Non-daily categories: pacing order (open, answered look-back, then locked).
    private(set) var displayQuestions: [Question] = []

    private var coupleId: UUID?
    private var currentUserId: UUID?
    private var sortedQuestions: [Question] = []
    private var realtimeObserverToken: UUID?

    init(category: QuestionCategory, supabase: SupabaseManager = .shared) {
        self.category = category
        self.supabase = supabase
    }

    var isDailySpark: Bool {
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
            sortedQuestions = []
            answers = [:]
            hasAnsweredAnyCategoryQuestionToday = false
            recomputeDerivedState()
            return
        }

        coupleId = couple.id
        self.currentUserId = currentUserId
        isLoading = true
        defer { isLoading = false }

        do {
            async let questionsTask = supabase.fetchQuestions(categoryId: category.id)
            async let pacingTask = supabase.fetchCategoryPacingInputs(coupleId: couple.id)

            questions = try await questionsTask
            sortedQuestions = CategoryQuestionPacing.sortedQuestions(questions)
            apply(try await pacingTask)
            await startRealtime(coupleId: couple.id)
        } catch {
            Log.data.error("Failed to load category questions: \(String(describing: error))")
        }
    }

    func revealState(for questionId: UUID) -> AnswerRevealState {
        guard let currentUserId, let answer = answers[questionId] else { return .unanswered }
        return answer.revealState(for: currentUserId)
    }

    /// Whether a question row should be blurred and untappable.
    func isQuestionLocked(_ question: Question) -> Bool {
        if isDailySpark {
            // Daily questions are exempt from the one-category-question-per-day limit.
            return !hasProgress(for: question.id) && question.id != currentDailyQuestion?.id
        }
        return CategoryQuestionPacing.isQuestionLocked(
            question: question,
            sortedQuestions: sortedQuestions,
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
            recomputeDerivedState()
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
            apply(try await supabase.fetchCategoryPacingInputs(coupleId: coupleId))
        } catch {
            Log.data.error("Failed to refresh category answers: \(String(describing: error))")
        }
    }

    /// Stores this category's answers and the couple-wide pacing flag, then rebuilds the lists.
    private func apply(_ pacingInputs: (answers: [CoupleAnswer], questions: [Question])) {
        let questionsById = Dictionary(uniqueKeysWithValues: pacingInputs.questions.map { ($0.id, $0) })
        hasAnsweredAnyCategoryQuestionToday = CategoryQuestionPacing.hasAnsweredAnyCategoryQuestionToday(
            answers: pacingInputs.answers,
            questionsById: questionsById
        )

        let questionIds = Set(questions.map(\.id))
        answers = Dictionary(
            pacingInputs.answers
                .filter { questionIds.contains($0.questionId) }
                .map { ($0.questionId, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        recomputeDerivedState()
    }

    /// Rebuilds the display lists once per answers change instead of on every view access.
    private func recomputeDerivedState() {
        guard isDailySpark else {
            currentDailyQuestion = nil
            answeredDailyQuestions = []
            displayQuestions = CategoryQuestionPacing.displayOrderedQuestions(
                questions,
                isLocked: { isQuestionLocked($0) },
                hasProgress: { hasProgress(for: $0.id) }
            )
            return
        }

        let revealedIds = Set(answers.values.filter(\.isRevealed).map(\.questionId))
        if let coupleId {
            currentDailyQuestion = DailyQuestionSelector.currentQuestion(
                from: questions,
                answeredQuestionIds: revealedIds,
                coupleId: coupleId
            )
        } else {
            currentDailyQuestion = nil
        }
        answeredDailyQuestions = sortedQuestions.filter {
            revealedIds.contains($0.id) && $0.id != currentDailyQuestion?.id
        }
        displayQuestions = []
    }
}
