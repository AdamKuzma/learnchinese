//
//  QuizView.swift
//  LearnChinese
//
//  Anki-style flip-card lesson scheduled by FSRS. Show the front, reveal the
//  answer, then self-grade Again / Hard / Good / Easy.
//

import SwiftUI
import SwiftData

struct QuizView: View {
    let cards: [Flashcard]

    @EnvironmentObject private var blocker: AppBlocker
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var progressRecords: [ItemProgress]

    @State private var current: Flashcard?
    @State private var frontIsChinese = true
    @State private var revealed = false
    @State private var previewIntervals: [FSRSRating: TimeInterval] = [:]
    @State private var correctCount = 0
    @State private var shownCount = 0
    @State private var finished = false
    @State private var quizMode: SessionMode = .standard
    @State private var questionTypeMode: QuestionTypeMode = .chineseToEnglish
    @State private var detailCard: Flashcard?
    @State private var energyGranted = 0
    @State private var sessionKeys: Set<String> = []
    @State private var recentKeys: [String] = []

    private var required: Int { quizMode.requiredCorrect }

    var body: some View {
        VStack(spacing: 24) {
            ProgressView(value: Double(min(correctCount, required)), total: Double(required)) {
                Text("\(min(correctCount, required)) / \(required) reviewed")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)

            if finished {
                finishedView
                Spacer()
            } else if let current {
                Spacer()
                cardFace(current)
                Spacer()
                controls(current)
                    .padding(.bottom, 8)
            } else {
                ContentUnavailableView(
                    "No vocabulary",
                    systemImage: "rectangle.on.rectangle",
                    description: Text("Add at least 1 vocabulary word to start a lesson.")
                )
                Spacer()
            }
        }
        .padding(.top)
        .appScreenBackground()
        .navigationTitle("Lesson")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel("Close")
            }
        }
        .onAppear {
            quizMode = blocker.sessionMode
            questionTypeMode = blocker.questionTypeMode
            nextCard()
        }
        .onDisappear {
            ChineseSentenceSpeaker.shared.stop()
        }
        .sheet(item: $detailCard) { card in
            FlashcardDetailsSheet(card: card)
        }
    }

    // MARK: - Card faces

    @ViewBuilder
    private func cardFace(_ card: Flashcard) -> some View {
        VStack(spacing: 10) {
            if frontIsChinese {
                hanziText(card, size: 64)
                if revealed {
                    if !card.pinyin.isEmpty {
                        Text(card.pinyin)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    Text(card.displayEnglish)
                        .font(.title2.weight(.medium))
                        .foregroundStyle(Color.appForeground)
                        .multilineTextAlignment(.center)
                }
            } else {
                Text(card.displayEnglish)
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(Color.appForeground)
                    .multilineTextAlignment(.center)
                if revealed {
                    hanziText(card, size: 56)
                    if !card.pinyin.isEmpty {
                        Text(card.pinyin)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical)
    }

    private func hanziText(_ card: Flashcard, size: CGFloat) -> some View {
        Button {
            detailCard = card
        } label: {
            Text(card.hanzi)
                .font(.system(size: size, weight: .semibold))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens word details, character breakdown, and example sentences")
    }

    // MARK: - Controls

    @ViewBuilder
    private func controls(_ card: Flashcard) -> some View {
        if revealed {
            HStack(spacing: 8) {
                ForEach(FSRSRating.allCases) { rating in
                    gradeButton(rating)
                }
            }
            .padding(.horizontal)
        } else {
            Button {
                revealed = true
            } label: {
                Text("Show Answer")
                    .font(.headline)
                    .foregroundStyle(Color.appForeground)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.appSecondaryBackground)
                    .overlay {
                        RoundedRectangle(cornerRadius: AppChrome.containerCornerRadius, style: .continuous)
                            .stroke(Color.appSecondaryBorder, lineWidth: 0.5)
                    }
                    .clipShape(
                        RoundedRectangle(cornerRadius: AppChrome.containerCornerRadius, style: .continuous)
                    )
                    .contentShape(
                        RoundedRectangle(cornerRadius: AppChrome.containerCornerRadius, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .padding(.horizontal)
        }
    }

    private func gradeButton(_ rating: FSRSRating) -> some View {
        Button {
            grade(rating)
        } label: {
            VStack(spacing: 4) {
                Text(intervalLabel(for: rating))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(rating.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.appForeground)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color.appSecondaryBackground)
            .overlay {
                RoundedRectangle(cornerRadius: AppChrome.containerCornerRadius, style: .continuous)
                    .stroke(Color.appSecondaryBorder, lineWidth: 0.5)
            }
            .clipShape(
                RoundedRectangle(cornerRadius: AppChrome.containerCornerRadius, style: .continuous)
            )
            .contentShape(
                RoundedRectangle(cornerRadius: AppChrome.containerCornerRadius, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    private var finishedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.open.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.appForeground)
            VStack(spacing: 6) {
                Text("Lesson complete")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Color.appForeground)
                Text(energyGranted > 0 ? "+\(energyGranted) min energy" : "Energy is full")
                    .font(.subheadline)
                    .foregroundStyle(Color.appMutedText)
            }
            Button {
                dismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(Color.appForeground)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.appSecondaryBackground)
                    .overlay {
                        RoundedRectangle(cornerRadius: AppChrome.containerCornerRadius, style: .continuous)
                            .stroke(Color.appSecondaryBorder, lineWidth: 0.5)
                    }
                    .clipShape(
                        RoundedRectangle(cornerRadius: AppChrome.containerCornerRadius, style: .continuous)
                    )
                    .contentShape(
                        RoundedRectangle(cornerRadius: AppChrome.containerCornerRadius, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding()
    }

    // MARK: - Session flow

    private func intervalLabel(for rating: FSRSRating) -> String {
        guard let interval = previewIntervals[rating] else { return "" }
        return FSRSIntervalLabel.string(for: interval)
    }

    private func grade(_ rating: FSRSRating) {
        AppHaptics.lightTap()
        guard let current else { return }
        ProgressService.recordReview(hanzi: current.hanzi, rating: rating, in: modelContext)
        if rating.isSuccess {
            correctCount += 1
        }
        if correctCount >= required {
            showLessonComplete()
        } else {
            nextCard()
        }
    }

    private func showLessonComplete() {
        ChineseSentenceSpeaker.shared.stop()
        energyGranted = quizMode.unlockMinutes
        finished = true
        SharedStore.recordActivity(.lesson)
        Task { @MainActor in
            energyGranted = blocker.addEnergy(minutes: quizMode.unlockMinutes)
        }
    }

    private func nextCard() {
        ChineseSentenceSpeaker.shared.stop()
        revealed = false
        guard let card = LessonScheduler.nextCard(
            cards: cards,
            progress: progressRecords,
            sessionKeys: sessionKeys,
            recentKeys: recentKeys,
            shownCount: shownCount
        ) else {
            current = nil
            return
        }

        let key = HanziNormalizer.normalize(card.hanzi)
        sessionKeys.insert(key)
        recentKeys.append(key)
        if recentKeys.count > LessonScheduler.recentHistoryLimit {
            recentKeys.removeFirst(recentKeys.count - LessonScheduler.recentHistoryLimit)
        }
        shownCount += 1

        switch questionTypeMode {
        case .chineseToEnglish:
            frontIsChinese = true
        case .englishToChinese:
            frontIsChinese = false
        case .mixed:
            frontIsChinese = Bool.random()
        }

        ProgressService.markShown(hanzi: card.hanzi, in: modelContext)
        previewIntervals = FSRSScheduler().preview(card: fsrsCard(for: card), now: .now)
        current = card
    }

    private func fsrsCard(for card: Flashcard) -> FSRSCard {
        let keys = Set(HanziNormalizer.lookupKeys(for: card.hanzi))
        return progressRecords.first { keys.contains($0.normalizedHanzi) }?.fsrsCard ?? FSRSCard()
    }
}
