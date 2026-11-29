//
//  FlashcardDetailsPrefetcher.swift
//  LearnChinese
//

import Foundation
import SwiftData

/// Fills flashcard details in the background and saves them on the word.
/// Opening Details shows a saved character breakdown, and loads it once if it is missing.
/// Deck-wide generation pauses while Details is open.
@MainActor
final class FlashcardDetailsPrefetcher {
    static let shared = FlashcardDetailsPrefetcher()

    enum Part: Hashable {
        case wordSyntax
        case exampleSentences
    }

    private struct Key: Hashable {
        let card: PersistentIdentifier
        let part: Part
    }

    private struct Request {
        let token = UUID()
        let task: Task<Void, Error>
    }

    private struct DetailJob {
        let card: Flashcard
        let part: Part
        let replacing: Bool
    }

    private let service: OpenAIFlashcardDetailsService
    private var inFlight: [Key: Request] = [:]
    private let maxConcurrentDetails = 1
    private var detailJobs: [DetailJob] = []
    private var activeDetailCount = 0
    private var detailContext: ModelContext?
    private var backgroundPaused = false

    init(service: OpenAIFlashcardDetailsService = .shared) {
        self.service = service
    }

    /// Call after the card has been saved; temporary IDs of unsaved cards change on save.
    func prefetch(_ card: Flashcard, in context: ModelContext, regenerate: Bool = false) {
        if regenerate || !isGenerated(.wordSyntax, for: card) {
            start(.wordSyntax, for: card, in: context, replacing: regenerate)
        }
        if regenerate || !isGenerated(.exampleSentences, for: card) {
            enqueue(card, part: .exampleSentences, in: context, front: true, replacing: regenerate)
        }
    }

    /// Holds the deck-wide backlog so opening one word does not compete with it.
    func setBackgroundUpdatesPaused(_ paused: Bool) {
        backgroundPaused = paused
        if !paused {
            drainDetailQueue()
        }
    }

    /// Generates saved breakdowns and example sentences for words added before background generation existed.
    func prefetchMissingDetails(in context: ModelContext) {
        guard let cards = try? context.fetch(FetchDescriptor<Flashcard>()) else { return }
        for card in cards where !card.hasGeneratedExampleSentences {
            enqueue(card, part: .exampleSentences, in: context, front: false, replacing: false)
        }
        for card in cards where !card.hasGeneratedWordSyntax {
            enqueue(card, part: .wordSyntax, in: context, front: false, replacing: false)
        }
    }

    func isPreparing(_ part: Part, for card: Flashcard) -> Bool {
        let id = card.persistentModelID
        return detailJobs.contains { $0.card.persistentModelID == id && $0.part == part } || isLoading(part, for: card)
    }

    func isLoading(_ part: Part, for card: Flashcard) -> Bool {
        inFlight[Key(card: card.persistentModelID, part: part)] != nil
    }

    /// Waits for an in-flight request, or starts one if the part is missing.
    func load(_ part: Part, for card: Flashcard, in context: ModelContext) async throws {
        detailJobs.removeAll { $0.card.persistentModelID == card.persistentModelID && $0.part == part }
        let key = Key(card: card.persistentModelID, part: part)
        while let request = inFlight[key] {
            do {
                try await request.task.value
                return
            } catch {
                guard let replacement = inFlight[key], replacement.token != request.token else { throw error }
            }
        }
        guard !isGenerated(part, for: card) else { return }
        try await start(part, for: card, in: context, replacing: false).value
    }

    func regenerate(_ part: Part, for card: Flashcard, in context: ModelContext) async throws {
        detailJobs.removeAll { $0.card.persistentModelID == card.persistentModelID && $0.part == part }
        try await start(part, for: card, in: context, replacing: true).value
    }

    private func enqueue(
        _ card: Flashcard,
        part: Part,
        in context: ModelContext,
        front: Bool,
        replacing: Bool
    ) {
        detailContext = context
        let id = card.persistentModelID
        if replacing {
            detailJobs.removeAll { $0.card.persistentModelID == id && $0.part == part }
        } else if detailJobs.contains(where: { $0.card.persistentModelID == id && $0.part == part }) || isLoading(part, for: card) {
            return
        }

        let job = DetailJob(card: card, part: part, replacing: replacing)
        if front {
            detailJobs.insert(job, at: 0)
        } else {
            detailJobs.append(job)
        }
        drainDetailQueue()
    }

    private func drainDetailQueue() {
        guard !backgroundPaused, let context = detailContext else { return }
        while activeDetailCount < maxConcurrentDetails, !detailJobs.isEmpty {
            let index = detailJobs.firstIndex { $0.part == .exampleSentences } ?? 0
            let job = detailJobs.remove(at: index)
            let card = job.card
            guard !card.isDeleted else { continue }
            if !job.replacing, isGenerated(job.part, for: card) { continue }
            activeDetailCount += 1
            let part = job.part
            let replacing = job.replacing
            Task { @MainActor in
                defer {
                    activeDetailCount -= 1
                    drainDetailQueue()
                }
                try? await start(part, for: card, in: context, replacing: replacing).value
            }
        }
    }

    private func isGenerated(_ part: Part, for card: Flashcard) -> Bool {
        switch part {
        case .wordSyntax: card.hasGeneratedWordSyntax
        case .exampleSentences: card.hasGeneratedExampleSentences
        }
    }

    @discardableResult
    private func start(
        _ part: Part,
        for card: Flashcard,
        in context: ModelContext,
        replacing: Bool
    ) -> Task<Void, Error> {
        let key = Key(card: card.persistentModelID, part: part)
        if let existing = inFlight[key] {
            guard replacing else { return existing.task }
            existing.task.cancel()
        }

        let hanzi = card.hanzi
        let pinyin = card.pinyin
        let english = card.english
        let service = service
        let task = Task { @MainActor in
            switch part {
            case .wordSyntax:
                let syntax = try await service.generateWordSyntax(hanzi: hanzi, pinyin: pinyin, english: english)
                try Task.checkCancellation()
                guard !card.isDeleted, card.hanzi == hanzi, card.pinyin == pinyin, card.english == english else { return }
                guard !syntax.characters.isEmpty else { return }
                card.applyWordSyntax(syntax)
            case .exampleSentences:
                let sentences = try await service.generateExampleSentences(hanzi: hanzi, pinyin: pinyin, english: english)
                try Task.checkCancellation()
                guard !card.isDeleted, card.hanzi == hanzi, card.pinyin == pinyin, card.english == english else { return }
                card.applyExampleSentences(sentences)
            }
            try context.save()
        }

        let request = Request(task: task)
        inFlight[key] = request
        Task { @MainActor [weak self] in
            _ = await task.result
            if self?.inFlight[key]?.token == request.token {
                self?.inFlight[key] = nil
            }
        }
        return task
    }
}
