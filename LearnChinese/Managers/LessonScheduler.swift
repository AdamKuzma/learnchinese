//
//  LessonScheduler.swift
//  LearnChinese
//
//  Builds the FSRS lesson queue: learning cards first, then reviews due today,
//  then new cards (capped per day), then ahead-of-schedule reviews as filler.
//

import Foundation

/// A deck entry stripped down to what the queue needs; value type so the
/// ordering logic is unit-testable without SwiftData.
struct LessonCandidate: Sendable {
    var key: String
    var fsrs: FSRSCard
    var introducedAt: Date?
    var createdAt: Date

    init(key: String, fsrs: FSRSCard = FSRSCard(), introducedAt: Date? = nil, createdAt: Date = .distantPast) {
        self.key = key
        self.fsrs = fsrs
        self.introducedAt = introducedAt
        self.createdAt = createdAt
    }
}

enum LessonScheduler {
    /// Learning/relearning cards due within this window are shown early (Anki's learn-ahead limit).
    static let learnAheadInterval: TimeInterval = 20 * 60
    /// Maximum number of brand-new cards introduced per calendar day.
    static let dailyNewCardLimit = 10
    /// When both reviews and new cards are waiting, every Nth card is a new one.
    static let newCardInterleave = 4
    /// A card is not repeated while it is among the last N shown, when avoidable.
    static let recentHistoryLimit = 3

    // MARK: - Flashcard-level API

    static func nextCard(
        cards: [Flashcard],
        progress: [ItemProgress],
        sessionKeys: Set<String> = [],
        recentKeys: [String] = [],
        shownCount: Int = 0,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Flashcard? {
        let (candidates, cardsByKey) = makeCandidates(cards: cards, progress: progress)
        guard let key = nextKey(
            candidates: candidates,
            sessionKeys: sessionKeys,
            recentKeys: recentKeys,
            shownCount: shownCount,
            now: now,
            calendar: calendar
        ) else {
            return nil
        }
        return cardsByKey[key]
    }

    /// Counts for the Home screen footer: cards due by end of today and new
    /// cards still introducible today.
    static func queueCounts(
        cards: [Flashcard],
        progress: [ItemProgress],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> (due: Int, new: Int) {
        let (candidates, _) = makeCandidates(cards: cards, progress: progress)
        let horizon = endOfToday(now, calendar: calendar)
        let due = candidates.filter { candidate in
            switch candidate.fsrs.state {
            case .new:
                return false
            case .learning, .relearning, .review:
                guard let dueAt = candidate.fsrs.due else { return true }
                return dueAt <= horizon
            }
        }.count
        let newCount = candidates.filter { $0.fsrs.state == .new }.count
        let remainingToday = max(0, dailyNewCardLimit - introducedTodayCount(candidates, now: now, calendar: calendar))
        return (due, min(newCount, remainingToday))
    }

    // MARK: - Queue ordering

    static func nextKey(
        candidates: [LessonCandidate],
        sessionKeys: Set<String> = [],
        recentKeys: [String] = [],
        shownCount: Int = 0,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> String? {
        guard !candidates.isEmpty else { return nil }

        let scheduler = FSRSScheduler()
        let recent = Set(recentKeys.suffix(recentHistoryLimit))
        let notRecent = candidates.filter { !recent.contains($0.key) }
        let horizon = endOfToday(now, calendar: calendar)

        func retrievability(_ candidate: LessonCandidate) -> Double {
            scheduler.retrievability(of: candidate.fsrs, now: now)
        }

        // 1. Learning/relearning cards due within the learn-ahead window, earliest due first.
        let learning = notRecent
            .filter { candidate in
                (candidate.fsrs.state == .learning || candidate.fsrs.state == .relearning)
                    && (candidate.fsrs.due ?? now) <= now.addingTimeInterval(learnAheadInterval)
            }
            .min { ($0.fsrs.due ?? now) < ($1.fsrs.due ?? now) }
        if let learning {
            return learning.key
        }

        // 2 & 3. Reviews due today (lowest retrievability first) interleaved
        // with new cards (oldest first, capped per day).
        let dueReviews = notRecent
            .filter { $0.fsrs.state == .review && ($0.fsrs.due ?? .distantFuture) <= horizon }
            .sorted { retrievability($0) < retrievability($1) }
        let newAllowed = introducedTodayCount(candidates, now: now, calendar: calendar) < dailyNewCardLimit
        let newCards = newAllowed
            ? notRecent.filter { $0.fsrs.state == .new }.sorted { $0.createdAt < $1.createdAt }
            : []

        if !newCards.isEmpty, !dueReviews.isEmpty {
            let isNewSlot = shownCount % newCardInterleave == newCardInterleave - 1
            return isNewSlot ? newCards[0].key : dueReviews[0].key
        }
        if let review = dueReviews.first {
            return review.key
        }
        if let newCard = newCards.first {
            return newCard.key
        }

        // 4. Fill: ahead-of-schedule reviews not yet seen this session,
        // closest to being due (lowest retrievability) first.
        let fill = notRecent
            .filter { $0.fsrs.state == .review && !sessionKeys.contains($0.key) }
            .min { retrievability($0) < retrievability($1) }
        if let fill {
            return fill.key
        }

        // Last resort: anything outside the recent window, preferring cards
        // that already have a memory state over introducing more new ones.
        let lastResort = notRecent.min { lhs, rhs in
            let lhsNew = lhs.fsrs.state == .new
            let rhsNew = rhs.fsrs.state == .new
            if lhsNew != rhsNew { return !lhsNew }
            return retrievability(lhs) < retrievability(rhs)
        }
        if let lastResort {
            return lastResort.key
        }

        // Deck smaller than the recent window: allow a repeat, earliest due first.
        return candidates.min { ($0.fsrs.due ?? .distantPast) < ($1.fsrs.due ?? .distantPast) }?.key
    }

    // MARK: - Helpers

    private static func makeCandidates(
        cards: [Flashcard],
        progress: [ItemProgress]
    ) -> ([LessonCandidate], [String: Flashcard]) {
        var cardsByKey: [String: Flashcard] = [:]
        var candidates: [LessonCandidate] = []
        candidates.reserveCapacity(cards.count)

        for card in cards {
            let key = HanziNormalizer.normalize(card.hanzi)
            guard !key.isEmpty, cardsByKey[key] == nil else { continue }
            cardsByKey[key] = card
            let record = progressRecord(for: key, in: progress)
            candidates.append(
                LessonCandidate(
                    key: key,
                    fsrs: record?.fsrsCard ?? FSRSCard(),
                    introducedAt: record?.introducedAt,
                    createdAt: card.createdAt
                )
            )
        }
        return (candidates, cardsByKey)
    }

    private static func progressRecord(for hanzi: String, in progress: [ItemProgress]) -> ItemProgress? {
        let keys = Set(HanziNormalizer.lookupKeys(for: hanzi))
        return progress.first { keys.contains($0.normalizedHanzi) }
    }

    private static func introducedTodayCount(
        _ candidates: [LessonCandidate],
        now: Date,
        calendar: Calendar
    ) -> Int {
        candidates.filter { candidate in
            guard let introducedAt = candidate.introducedAt else { return false }
            return calendar.isDate(introducedAt, inSameDayAs: now)
        }.count
    }

    private static func endOfToday(_ now: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: 1, to: start) ?? now.addingTimeInterval(FSRSScheduler.secondsPerDay)
    }
}
