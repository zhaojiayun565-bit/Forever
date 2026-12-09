import SwiftUI

/// Lists questions in a category with answer-to-reveal detail.
/// Daily Spark (365+ questions) lazily shows only today's sticky question and the answered ones.
struct CategoryQuestionsView: View {
    @Environment(AppStateManager.self) private var state

    let category: QuestionCategory

    @State private var viewModel: CategoryQuestionsViewModel

    init(category: QuestionCategory) {
        self.category = category
        _viewModel = State(initialValue: CategoryQuestionsViewModel(category: category))
    }

    private var partnerName: String {
        state.partnerDisplayName
    }

    var body: some View {
        Group {
            if viewModel.isLoading && viewModel.questions.isEmpty {
                ProgressView()
            } else if viewModel.questions.isEmpty {
                ContentUnavailableView(
                    "No Questions",
                    systemImage: "questionmark.circle",
                    description: Text("Questions for this category will appear here.")
                )
            } else if viewModel.isDailySpark {
                dailySparkList
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        ForEach(viewModel.displayQuestions) { question in
                            questionRow(question)
                        }
                    }
                    .padding(20)
                }
            }
        }
        .background(Color(UIColor.systemGroupedBackground))
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.hidden, for: .tabBar)
        .task {
            await viewModel.load(
                couple: state.currentCouple,
                currentUserId: state.currentUser?.id
            )
        }
        .onDisappear {
            Task { await viewModel.stopRealtime() }
        }
    }

    /// Lazy list of today's question plus answered ones, using the same cards as other topics.
    private var dailySparkList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if let current = viewModel.currentDailyQuestion {
                    sectionHeader("Today's Question")
                    questionRow(current)
                }

                if !viewModel.answeredDailyQuestions.isEmpty {
                    sectionHeader("Answered (\(viewModel.answeredDailyQuestions.count))")
                        .padding(.top, 8)
                    ForEach(viewModel.answeredDailyQuestions) { question in
                        questionRow(question)
                    }
                }
            }
            .padding(20)
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(ForeverFont.subheader(.footnote))
            .textCase(.uppercase)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func questionRow(_ question: Question) -> some View {
        let locked = viewModel.isQuestionLocked(question)

        if locked {
            questionCard(question)
                .questionCardLockOverlay(isLocked: true)
        } else {
            NavigationLink {
                QuestionAnswerView(
                    question: question,
                    partnerName: partnerName,
                    userId: state.currentUser?.id,
                    viewModel: viewModel
                )
            } label: {
                questionCard(question)
            }
            .buttonStyle(.plain)
        }
    }

    private func questionCard(_ question: Question) -> some View {
        CategoryQuestionCard(
            questionText: question.questionText,
            revealState: viewModel.revealState(for: question.id),
            partnerName: partnerName
        )
    }
}
