//
//  FlashcardDetailsSheet.swift
//  LearnChinese
//

import SwiftData
import SwiftUI
import UIKit

struct FlashcardDetailsSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Bindable var card: Flashcard

    @State private var isLoadingBreakdown = false
    @State private var isGeneratingSentences = false
    @State private var errorMessage: String?
    @State private var savedVocabularyHanzi: Set<String> = []
    @State private var vocabularyHanzi: Set<String> = []
    @State private var showEdit = false

    private let prefetcher = FlashcardDetailsPrefetcher.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    AppLabeledBlock(title: card.cardKind == .grammar ? "Grammar" : "Word") {
                        wordCard
                    }

                    AppLabeledBlock(title: "Character breakdown") {
                        characterBreakdownCard
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        sectionHeader(
                            title: "Example sentences",
                            isLoading: isGeneratingSentences && !card.exampleSentences.isEmpty,
                            action: { Task { await refreshSentences() } }
                        )
                        .padding(.horizontal, 4)

                        exampleSentencesCard
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .appRaisedCard()
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .appRaisedCard()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .appScreenBackground()
            .navigationTitle("Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .accessibilityLabel("Done")
                }
            }
            .onAppear {
                prefetcher.setBackgroundUpdatesPaused(true)
            }
            .onDisappear {
                prefetcher.setBackgroundUpdatesPaused(false)
            }
            .task {
                if vocabularyHanzi.isEmpty {
                    vocabularyHanzi = savedHanzi(in: context)
                }
                async let breakdown: Void = loadBreakdownIfNeeded()
                async let sentences: Void = loadSentencesIfNeeded()
                _ = await (breakdown, sentences)
            }
            .sheet(isPresented: $showEdit) {
                NavigationStack {
                    AddCardView(kind: card.cardKind, card: card)
                }
                .appScreenBackground()
            }
        }
    }

    private var wordCard: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 4) {
                    Text(card.hanzi)
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(Color.appForeground)
                        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .contextMenu {
                        Button {
                            UIPasteboard.general.string = card.hanzi
                        } label: {
                            Label("Copy", systemImage: "doc.on.doc")
                        }
                        Button {
                            showEdit = true
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        Button {
                            moveCardKind()
                        } label: {
                            Label(
                                card.cardKind == .grammar ? "Move to Vocabulary" : "Move to Grammar",
                                systemImage: "arrow.left.arrow.right"
                            )
                        }
                    } preview: {
                        Text(card.hanzi)
                            .font(.largeTitle.weight(.semibold))
                            .foregroundStyle(Color.appForeground)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                            .background(
                                Color.appSecondaryBackground,
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )
                    }
                    .tint(Color.appForeground)
                    ChineseSpeakButton(text: card.hanzi)
                }
                if !card.pinyin.isEmpty {
                    Text(card.pinyin)
                        .foregroundStyle(.secondary)
                }
                Text(card.displayEnglish)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !card.partsOfSpeech.isEmpty {
                VStack(alignment: .trailing, spacing: 6) {
                    ForEach(Array(card.partsOfSpeech.enumerated()), id: \.offset) { _, part in
                        Text(PartOfSpeechLabel.displayName(for: part))
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.appForeground.opacity(0.08))
                            )
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var characterBreakdownCard: some View {
        if !card.characterBreakdown.isEmpty {
            characterBreakdownRow(card.characterBreakdown)
        } else if isLoadingBreakdown {
            centeredSpinner
        } else {
            Text("No character breakdown yet.")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var exampleSentencesCard: some View {
        if isGeneratingSentences && card.exampleSentences.isEmpty {
            centeredSpinner
        } else if card.exampleSentences.isEmpty {
            if !prefetcher.isPreparing(.exampleSentences, for: card) {
                Text("No example sentences yet.")
                    .foregroundStyle(.secondary)
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(card.exampleSentences.enumerated()), id: \.offset) { index, sentence in
                    if index > 0 {
                        Color.appSecondaryBorder
                            .frame(height: 0.5)
                    }
                    exampleSentenceRow(sentence)
                }
            }
        }
    }

    private func exampleSentenceRow(_ sentence: FlashcardExampleSentence) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            TappableChineseSentence(
                words: sentenceWords(sentence),
                font: .title3,
                savedHanzi: savedVocabulary,
                onToggle: toggleWordInFlashcards,
                lineSpacing: 1,
                wordVerticalPadding: 0
            )

            if !sentence.english.isEmpty {
                Text(sentence.english)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sentenceWords(_ sentence: FlashcardExampleSentence) -> [MissionWord] {
        let groups = ExampleSentenceWords.grouped(tokens: sentence.tokens)
        let words = groups.isEmpty
            ? ChineseWordSegmenter.segment(sentence.chinese)
            : groups.map(\.word)
        return words.map(resolvedWord)
    }

    private func resolvedWord(_ word: MissionWord) -> MissionWord {
        let hanzi = word.hanzi.trimmingCharacters(in: .whitespacesAndNewlines)
        let known = card.hanzi.trimmingCharacters(in: .whitespacesAndNewlines)
        guard hanzi == known else { return word }
        return MissionWord(
            hanzi: card.hanzi,
            pinyin: card.pinyin.isEmpty ? word.pinyin : card.pinyin,
            english: card.displayEnglish.isEmpty ? word.english : card.displayEnglish
        )
    }

    private func characterBreakdownRow(_ items: [FlashcardCharacterMeaning]) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                VStack(spacing: 6) {
                    Text(item.pinyin.isEmpty ? " " : item.pinyin)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(item.hanzi)
                        .font(.system(size: 40, weight: .medium))
                    Text(item.meaning)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var centeredSpinner: some View {
        HStack {
            Spacer()
            ProgressView()
            Spacer()
        }
        .padding(.vertical, 12)
    }

    private func sectionHeader(title: String, isLoading: Bool, action: @escaping () -> Void) -> some View {
        HStack {
            AppSectionHeader(title: title)
            Spacer()
            Button(action: action) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .imageScale(.small)
                }
            }
            .disabled(isLoading)
            .accessibilityLabel("Regenerate \(title)")
        }
    }

    @MainActor
    private func loadBreakdownIfNeeded() async {
        guard card.characterBreakdown.isEmpty else { return }
        isLoadingBreakdown = true
        defer { isLoadingBreakdown = false }
        do {
            try await prefetcher.load(.wordSyntax, for: card, in: context)
        } catch {
            presentError(error)
        }
    }

    @MainActor
    private func loadSentencesIfNeeded() async {
        guard card.exampleSentences.isEmpty else { return }
        isGeneratingSentences = true
        defer { isGeneratingSentences = false }
        do {
            try await prefetcher.load(.exampleSentences, for: card, in: context)
        } catch {
            presentError(error)
        }
    }

    @MainActor
    private func refreshSentences() async {
        guard !isGeneratingSentences else { return }
        errorMessage = nil
        isGeneratingSentences = true
        do {
            try await prefetcher.regenerate(.exampleSentences, for: card, in: context)
        } catch {
            presentError(error)
        }
        isGeneratingSentences = false
    }

    private func presentError(_ error: Error) {
        let message = error.localizedDescription
        if let errorMessage, !errorMessage.contains(message) {
            self.errorMessage = errorMessage + "\n" + message
        } else {
            errorMessage = message
        }
    }

    private var savedVocabulary: Set<String> {
        vocabularyHanzi.union(savedVocabularyHanzi)
    }

    private func savedHanzi(in context: ModelContext) -> Set<String> {
        let stored = (try? context.fetch(FetchDescriptor<Flashcard>())) ?? []
        return Set(
            stored
                .filter { $0.cardKind == .vocabulary }
                .map { normalizedHanzi($0.hanzi) }
        )
    }

    private func moveCardKind() {
        card.cardKind = card.cardKind == .grammar ? .vocabulary : .grammar
        try? context.save()
    }

    private func normalizedHanzi(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func existingFlashcard(for hanzi: String) -> Flashcard? {
        let target = normalizedHanzi(hanzi)
        let stored = (try? context.fetch(FetchDescriptor<Flashcard>())) ?? []
        return stored.first { normalizedHanzi($0.hanzi) == target && $0.cardKind == .vocabulary }
    }

    private func toggleWordInFlashcards(_ word: MissionWord) {
        let hanzi = normalizedHanzi(word.hanzi)
        guard !hanzi.isEmpty else { return }
        if hanzi == normalizedHanzi(card.hanzi), card.cardKind == .vocabulary {
            return
        }

        if savedVocabulary.contains(hanzi) {
            if let existing = existingFlashcard(for: hanzi) {
                context.delete(existing)
                try? context.save()
            }
            vocabularyHanzi.remove(hanzi)
            savedVocabularyHanzi.remove(hanzi)
            return
        }

        AppHaptics.addedItem()
        saveFlashcard(word)
    }

    private func saveFlashcard(_ word: MissionWord) {
        let hanzi = normalizedHanzi(word.hanzi)
        guard existingFlashcard(for: hanzi) == nil else {
            savedVocabularyHanzi.insert(hanzi)
            return
        }

        let newCard = Flashcard(
            hanzi: hanzi,
            pinyin: word.pinyin.trimmingCharacters(in: .whitespacesAndNewlines),
            english: word.english.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        context.insert(newCard)
        try? context.save()
        vocabularyHanzi.insert(hanzi)
        savedVocabularyHanzi.insert(hanzi)
        prefetcher.prefetch(newCard, in: context)
    }
}
