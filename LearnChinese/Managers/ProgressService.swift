//
//  ProgressService.swift
//  LearnChinese
//

import Foundation
import SwiftData

enum ProgressService {
    /// Marks records whose legacy progress has been seeded into FSRS.
    static let currentSchedulerVersion = 1
    /// Seeded stability doubles per distinct practice day but never exceeds
    /// this cap, so migrated words start with at most 1 star.
    static let maxSeededStabilityDays = 21.0

    static func status(
        hasFlashcard: Bool,
        starCount: Int
    ) -> LearningStatus {
        MasteryCriteria.status(hasFlashcard: hasFlashcard, starCount: starCount)
    }

    static func status(
        for hanzi: String,
        cards: [Flashcard],
        progress: [ItemProgress],
        now: Date = .now
    ) -> LearningStatus {
        let key = HanziNormalizer.normalize(hanzi)
        let hasFlashcard = cards.contains { HanziNormalizer.normalize($0.hanzi) == key }
        let record = progressRecord(for: key, in: progress)
        return status(
            hasFlashcard: hasFlashcard,
            starCount: VocabStars.count(for: record, now: now)
        )
    }

    /// Applies an FSRS review. Successful ratings (Hard/Good/Easy) also keep
    /// the legacy confirmation counters, day keys, and activity log updated.
    @discardableResult
    static func recordReview(
        hanzi: String,
        rating: FSRSRating,
        in context: ModelContext,
        at date: Date = .now,
        calendar: Calendar = .current
    ) -> ItemProgress {
        let record = progress(for: hanzi, in: context)
        applyReview(on: record, rating: rating, at: date, calendar: calendar)
        record.lastShownAt = date
        if rating.isSuccess {
            record.lessonConfirmations += 1
            recordSuccessfulActivity(on: record, kind: .recall, at: date, calendar: calendar)
            recordActivity(on: date, in: context, calendar: calendar)
        }
        try? context.save()
        return record
    }

    @discardableResult
    static func recordMissionCompletion(
        hanzi: String,
        in context: ModelContext,
        at date: Date = .now,
        calendar: Calendar = .current
    ) -> ItemProgress {
        let record = progress(for: hanzi, in: context)
        record.dailyMissionCompletions += 1
        // Producing the word in a mission sentence is real recall evidence.
        applyReview(on: record, rating: .good, at: date, calendar: calendar)
        recordSuccessfulActivity(on: record, kind: .mission, at: date, calendar: calendar)
        recordActivity(on: date, in: context, calendar: calendar)
        try? context.save()
        return record
    }

    private static func applyReview(
        on record: ItemProgress,
        rating: FSRSRating,
        at date: Date,
        calendar: Calendar
    ) {
        if record.fsrsCard.state == .new, record.introducedAt == nil {
            record.introducedAt = date
        }
        updateRecallScore(on: record, rating: rating, at: date, calendar: calendar)
        record.schedulerVersion = currentSchedulerVersion
        record.fsrsCard = FSRSScheduler().review(card: record.fsrsCard, rating: rating, now: date)
    }

    /// Only the first answer of a day counts: later same-day answers come
    /// after the learner has already seen the card.
    private static func updateRecallScore(
        on record: ItemProgress,
        rating: FSRSRating,
        at date: Date,
        calendar: Calendar
    ) {
        if record.recallScore < 0 {
            record.recallScore = VocabStars.initialScore(for: record)
        }
        let day = DayKeyStore.key(for: date, calendar: calendar)
        guard record.recallScoreDay != day else { return }

        let card = record.fsrsCard
        var onTime = true
        if let last = card.lastReview, let due = card.due, due > last {
            onTime = date >= last.addingTimeInterval(due.timeIntervalSince(last) / 2)
        }
        record.recallScore = VocabStars.applying(rating, onTime: onTime, to: record.recallScore)
        record.recallScoreDay = day
    }

    /// One-time migration: converts legacy confirmation counts into an
    /// approximate FSRS memory state so practiced words are not treated as new.
    static func seedFSRSIfNeeded(
        in context: ModelContext,
        now: Date = .now
    ) {
        let records = (try? context.fetch(FetchDescriptor<ItemProgress>())) ?? []
        var didChange = false
        for record in records where record.schedulerVersion < currentSchedulerVersion {
            record.schedulerVersion = currentSchedulerVersion
            didChange = true
            guard record.lessonConfirmations > 0, record.fsrsCard.state == .new else { continue }

            let scheduler = FSRSScheduler()
            let days = max(1, record.reviewDayCount)
            let stability = min(2.3 * pow(2.0, Double(days - 1)), maxSeededStabilityDays)
            let lastReview = record.lastActivityAt ?? record.lastShownAt ?? now

            var card = FSRSCard()
            card.state = .review
            card.stability = stability
            card.difficulty = scheduler.initialDifficulty(for: .good)
            card.lastReview = lastReview
            card.reps = record.lessonConfirmations
            let intervalDays = scheduler.nextIntervalDays(stability: stability)
            card.due = lastReview.addingTimeInterval(intervalDays * FSRSScheduler.secondsPerDay)
            record.fsrsCard = card
            record.introducedAt = record.firstActivityAt ?? lastReview
        }
        if didChange {
            try? context.save()
        }
    }

    @discardableResult
    static func markShown(hanzi: String, in context: ModelContext, at date: Date = .now) -> ItemProgress {
        let record = progress(for: hanzi, in: context)
        record.lastShownAt = date
        try? context.save()
        return record
    }

    static func recordActivity(
        on date: Date = .now,
        in context: ModelContext,
        calendar: Calendar = .current
    ) {
        let start = calendar.startOfDay(for: date)
        let existing = (try? context.fetch(FetchDescriptor<DailyActivity>())) ?? []
        if let match = existing.first(where: { calendar.isDate($0.dayStart, inSameDayAs: start) }) {
            match.count += 1
        } else {
            context.insert(DailyActivity(dayStart: start, count: 1))
        }
    }

    static func snapshot(
        cards: [Flashcard],
        progress: [ItemProgress],
        catalog: HSKCatalog = .bundled
    ) -> HSKProgressSnapshot {
        let vocabCards = cards.filter { $0.cardKind == .vocabulary }
        let addedKeys = Set(vocabCards.map { HanziNormalizer.normalize($0.hanzi) }.filter { !$0.isEmpty })
        let progressByKey = Dictionary(uniqueKeysWithValues: progress.map { ($0.normalizedHanzi, $0) })

        var cumulativeLearning = 0
        var cumulativeMastered = 0
        var cumulativeCatalog = 0
        let levels = HSKRange.levels.map { level -> HSKLevelProgress in
            let vocabWords = catalog.vocab(level: level)
            var vocabLearning = 0
            var vocabMastered = 0
            for word in vocabWords {
                switch cardStatus(for: word.hanzi, addedKeys: addedKeys, progressByKey: progressByKey) {
                case .learning: vocabLearning += 1
                case .mastered: vocabMastered += 1
                case .notLearned: break
                }
            }
            cumulativeLearning += vocabLearning
            cumulativeMastered += vocabMastered
            cumulativeCatalog += vocabWords.count
            let learned = cumulativeLearning + cumulativeMastered
            let published = catalog.publishedCumulativeTotals[level] ?? cumulativeCatalog
            return HSKLevelProgress(
                level: level,
                vocabTotal: max(published, learned),
                vocabLearning: cumulativeLearning,
                vocabMastered: cumulativeMastered
            )
        }

        return HSKProgressSnapshot(levels: Array(levels))
    }

    static func progress(
        for level: Int,
        cards: [Flashcard],
        progress: [ItemProgress],
        catalog: HSKCatalog = .bundled
    ) -> HSKLevelProgress {
        let clamped = min(max(level, HSKRange.levels.lowerBound), HSKRange.levels.upperBound)
        let vocabCards = cards.filter { $0.cardKind == .vocabulary }
        let addedKeys = Set(vocabCards.map { HanziNormalizer.normalize($0.hanzi) }.filter { !$0.isEmpty })
        let progressByKey = Dictionary(uniqueKeysWithValues: progress.map { ($0.normalizedHanzi, $0) })

        var vocabLearning = 0
        var vocabMastered = 0
        var catalogCount = 0
        for candidate in HSKRange.levels where candidate <= clamped {
            let vocabWords = catalog.vocab(level: candidate)
            catalogCount += vocabWords.count
            for word in vocabWords {
                switch cardStatus(for: word.hanzi, addedKeys: addedKeys, progressByKey: progressByKey) {
                case .learning: vocabLearning += 1
                case .mastered: vocabMastered += 1
                case .notLearned: break
                }
            }
        }

        let learned = vocabLearning + vocabMastered
        let published = catalog.publishedCumulativeTotals[clamped] ?? catalogCount
        return HSKLevelProgress(
            level: clamped,
            vocabTotal: max(published, learned),
            vocabLearning: vocabLearning,
            vocabMastered: vocabMastered
        )
    }

    static func learningDeckTargets(
        cards: [Flashcard],
        progress: [ItemProgress],
        range: HSKRange,
        catalog: HSKCatalog = .bundled
    ) -> [Flashcard] {
        cards.filter { card in
            guard card.cardKind == .vocabulary else { return false }
            guard let level = catalog.vocab(for: card.hanzi)?.level, range.contains(level) else {
                return false
            }
            return status(for: card.hanzi, cards: cards, progress: progress) == .learning
        }
    }

    static func progress(for hanzi: String, in context: ModelContext) -> ItemProgress {
        let key = HanziNormalizer.normalize(hanzi)
        var descriptor = FetchDescriptor<ItemProgress>(
            predicate: #Predicate { $0.normalizedHanzi == key }
        )
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let created = ItemProgress(normalizedHanzi: key)
        context.insert(created)
        return created
    }

    private static func progressRecord(for hanzi: String, in progress: [ItemProgress]) -> ItemProgress? {
        let keys = Set(HanziNormalizer.lookupKeys(for: hanzi))
        return progress.first { keys.contains($0.normalizedHanzi) }
    }

    private static func cardStatus(
        for hanzi: String,
        addedKeys: Set<String>,
        progressByKey: [String: ItemProgress]
    ) -> LearningStatus {
        let keys = Set(HanziNormalizer.lookupKeys(for: hanzi))
        let hasCard = addedKeys.contains(where: { keys.contains($0) })
        let record = keys.compactMap { progressByKey[$0] }.first
        return status(
            hasFlashcard: hasCard,
            starCount: VocabStars.count(for: record)
        )
    }

    private enum StarActivityKind {
        case recall
        case mission
    }

    private static func recordSuccessfulActivity(
        on record: ItemProgress,
        kind: StarActivityKind,
        at date: Date,
        calendar: Calendar
    ) {
        let key = DayKeyStore.key(for: date, calendar: calendar)
        switch kind {
        case .recall:
            var days = record.recallDayKeys
            days.insert(key)
            record.recallDayKeys = days
        case .mission:
            var days = record.missionDayKeys
            days.insert(key)
            record.missionDayKeys = days
        }

        if let first = record.firstActivityAt {
            record.firstActivityAt = min(first, date)
        } else {
            record.firstActivityAt = date
        }
        if let last = record.lastActivityAt {
            record.lastActivityAt = max(last, date)
        } else {
            record.lastActivityAt = date
        }
    }
}
