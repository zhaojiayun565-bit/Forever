import SwiftUI

/// Lists questions in a category with answer-to-reveal detail.
/// For Daily Spark (365+ questions), only the current question and answered ones are shown
/// to avoid performance issues and to match the Us tab's sticky question behavior.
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

    private var isDailySpark: Bool {
        category.title == CategoryQuestionPacing.dailySparkCategoryTitle
    }

    var body: some View {
        Group {
            if viewModel.isLoading && viewModel.displayQuestions.isEmpty {
                ProgressView()
            } else if viewModel.displayQuestions.isEmpty {
                ContentUnavailableView(
                    "No Questions",
                    systemImage: "questionmark.circle",
                    description: Text("Questions for this category will appear here.")
                )
            } else {
                questionList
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

    private var questionList: some View {
        List {
            if isDailySpark {
                dailySparkSection
            } else {
                regularCategorySection
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    @ViewBuilder
    private var dailySparkSection: some View {
        if let current = viewModel.currentDailyQuestion {
            Section {
                questionRow(current)
            } header: {
                Text("Today's Question")
            }
        }

        let answeredQuestions = viewModel.displayQuestions.filter { viewModel.revealState(for: $0.id) == .revealed }
        if !answeredQuestions.isEmpty {
            Section {
                ForEach(answeredQuestions) { question in
                    questionRow(question)
                }
            } header: {
                Text("Answered (\(answeredQuestions.count))")
            }
        }
    }

    @ViewBuilder
    private var regularCategorySection: some View {
        ForEach(viewModel.displayQuestions) { question in
            questionRow(question)
        }
    }

    @ViewBuilder
    private func questionRow(_ question: Question) -> some View {
        let locked = viewModel.isQuestionLocked(question)

        if locked {
            questionRowContent(question)
                .questionCardLockOverlay(isLocked: true)
                .listRowBackground(Color(.secondarySystemGroupedBackground))
        } else {
            NavigationLink {
                QuestionAnswerView(
                    question: question,
                    partnerName: partnerName,
                    userId: state.currentUser?.id,
                    viewModel: viewModel
                )
            } label: {
                questionRowContent(question)
            }
            .listRowBackground(Color(.secondarySystemGroupedBackground))
        }
    }

    private func questionRowContent(_ question: Question) -> some View {
        let revealState = viewModel.revealState(for: question.id)

        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(question.questionText)
                    .font(ForeverFont.header(.headline))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                statusSubtitle(for: revealState)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
    }

    @ViewBuilder
    private func statusSubtitle(for revealState: AnswerRevealState) -> some View {
        switch revealState {
        case .unanswered:
            Text("Not answered")
                .font(ForeverFont.subheader(.subheadline))
                .foregroundStyle(.secondary)
        case .waiting:
            (Text("Waiting for ")
                + Text(partnerName).foregroundStyle(QuestionsTheme.accent))
                .font(ForeverFont.subheader(.subheadline))
                .foregroundStyle(.secondary)
        case .revealed:
            Text("Revealed")
                .font(ForeverFont.subheader(.subheadline))
                .foregroundStyle(QuestionsTheme.accent)
        }
    }
}
