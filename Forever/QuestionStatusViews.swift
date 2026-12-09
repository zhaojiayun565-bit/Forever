import SwiftUI

/// One-line answer status for a question row ("Not answered", "<Partner> answered · Your turn", …).
struct QuestionStatusSubtitle: View {
    let revealState: AnswerRevealState
    let partnerName: String

    var body: some View {
        switch revealState {
        case .unanswered:
            Text("Not answered")
                .font(ForeverFont.subheader(.subheadline))
                .foregroundStyle(.secondary)
        case .partnerAnswered:
            (Text(partnerName).foregroundStyle(QuestionsTheme.accent)
                + Text(" answered · Your turn"))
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

/// Inline notice that the partner already answered and the user's answer unlocks theirs.
struct PartnerAnsweredNotice: View {
    let partnerName: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "bubble.left.fill")
                .foregroundStyle(QuestionsTheme.accent)
            (Text(partnerName).foregroundStyle(QuestionsTheme.accent)
                + Text(" answered — answer yours to reveal"))
                .font(ForeverFont.subheader(.subheadline))
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Rounded card row for a category question, with a single trailing chevron.
struct CategoryQuestionCard: View {
    let questionText: String
    let revealState: AnswerRevealState
    let partnerName: String

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(questionText)
                    .font(ForeverFont.header(.headline))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                QuestionStatusSubtitle(revealState: revealState, partnerName: partnerName)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
    }
}
