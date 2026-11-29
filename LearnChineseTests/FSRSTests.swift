//
//  FSRSTests.swift
//  LearnChineseTests
//

import Foundation
import SwiftData
import Testing
@testable import LearnChinese

/// Deterministic RNG for fuzz tests.
nonisolated struct SeededRNG: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state
    }
}

struct FSRSSchedulerTests {
    private let scheduler = FSRSScheduler()
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    private func reviewCard(
        stability: Double,
        difficulty: Double = 5,
        daysSinceReview: Double,
        streak: Int = 2
    ) -> FSRSCard {
        var card = FSRSCard()
        card.state = .review
        card.stability = stability
        card.difficulty = difficulty
        card.lastReview = now.addingTimeInterval(-daysSinceReview * FSRSScheduler.secondsPerDay)
        card.due = now
        card.reps = 3
        card.successStreak = streak
        return card
    }

    // MARK: - Memory model

    @Test func initialStabilityMatchesFirstFourWeights() {
        #expect(scheduler.initialStability(for: .again) == 0.212)
        #expect(scheduler.initialStability(for: .hard) == 1.2931)
        #expect(scheduler.initialStability(for: .good) == 2.3065)
        #expect(scheduler.initialStability(for: .easy) == 8.2956)
    }

    @Test func initialDifficultyDecreasesWithBetterRatings() {
        let again = scheduler.initialDifficulty(for: .again)
        let good = scheduler.initialDifficulty(for: .good)
        let easy = scheduler.initialDifficulty(for: .easy)
        #expect(again > good)
        #expect(good > easy)
        #expect(again <= 10)
        #expect(easy >= 1)
    }

    @Test func retrievabilityIsNinetyPercentWhenElapsedEqualsStability() {
        let r = scheduler.retrievability(elapsedDays: 10, stability: 10)
        #expect(abs(r - 0.9) < 0.0001)
    }

    @Test func nextIntervalEqualsStabilityAtDefaultRetention() {
        #expect(scheduler.nextIntervalDays(stability: 10) == 10)
        #expect(scheduler.nextIntervalDays(stability: 0.3) == 1)
    }

    // MARK: - New cards and learning steps

    @Test func newCardWalksLearningSteps() {
        var rng = SeededRNG(seed: 7)

        let again = scheduler.review(card: FSRSCard(), rating: .again, now: now, rng: &rng)
        #expect(again.state == .learning)
        #expect(again.step == 0)
        #expect(again.due == now.addingTimeInterval(60))
        #expect(again.stability == 0.212)

        let hard = scheduler.review(card: FSRSCard(), rating: .hard, now: now, rng: &rng)
        #expect(hard.state == .learning)
        #expect(hard.due == now.addingTimeInterval((60 + 600) / 2))

        let good = scheduler.review(card: FSRSCard(), rating: .good, now: now, rng: &rng)
        #expect(good.state == .learning)
        #expect(good.step == 1)
        #expect(good.due == now.addingTimeInterval(600))

        let easy = scheduler.review(card: FSRSCard(), rating: .easy, now: now, rng: &rng)
        #expect(easy.state == .review)
        #expect(easy.due != nil)
        #expect(easy.due! >= now.addingTimeInterval(FSRSScheduler.secondsPerDay))
    }

    @Test func goodOnLastLearningStepGraduatesToReview() {
        var rng = SeededRNG(seed: 7)
        let first = scheduler.review(card: FSRSCard(), rating: .good, now: now, rng: &rng)
        let tenMinutesLater = now.addingTimeInterval(600)
        let second = scheduler.review(card: first, rating: .good, now: tenMinutesLater, rng: &rng)
        #expect(second.state == .review)
        #expect(second.due! >= tenMinutesLater.addingTimeInterval(FSRSScheduler.secondsPerDay))
        #expect(second.reps == 2)
        #expect(second.successStreak == 2)
    }

    @Test func againInLearningResetsTheStep() {
        var rng = SeededRNG(seed: 7)
        let first = scheduler.review(card: FSRSCard(), rating: .good, now: now, rng: &rng)
        #expect(first.step == 1)
        let second = scheduler.review(card: first, rating: .again, now: now.addingTimeInterval(600), rng: &rng)
        #expect(second.state == .learning)
        #expect(second.step == 0)
        #expect(second.successStreak == 0)
        // Learning-stage Again is not a lapse.
        #expect(second.lapses == 0)
    }

    // MARK: - Review state

    @Test func lapseMovesToRelearningAndCutsStability() {
        var rng = SeededRNG(seed: 7)
        let card = reviewCard(stability: 20, daysSinceReview: 20)
        let lapsed = scheduler.review(card: card, rating: .again, now: now, rng: &rng)
        #expect(lapsed.state == .relearning)
        #expect(lapsed.lapses == 1)
        #expect(lapsed.successStreak == 0)
        #expect(lapsed.stability! < 20)
        #expect(lapsed.due == now.addingTimeInterval(600))

        let recovered = scheduler.review(
            card: lapsed,
            rating: .good,
            now: now.addingTimeInterval(600),
            rng: &rng
        )
        #expect(recovered.state == .review)
    }

    @Test func successfulReviewGrowsStabilityInRatingOrder() {
        var rng = SeededRNG(seed: 7)
        let card = reviewCard(stability: 20, daysSinceReview: 20)
        let hard = scheduler.review(card: card, rating: .hard, now: now, rng: &rng)
        let good = scheduler.review(card: card, rating: .good, now: now, rng: &rng)
        let easy = scheduler.review(card: card, rating: .easy, now: now, rng: &rng)
        #expect(hard.stability! > 20)
        #expect(hard.stability! < good.stability!)
        #expect(good.stability! < easy.stability!)
        #expect(hard.state == .review)
        #expect(hard.difficulty! > good.difficulty!)
        #expect(good.difficulty! > easy.difficulty!)
    }

    @Test func sameDayGoodReviewNeverShrinksStability() {
        var rng = SeededRNG(seed: 7)
        let card = reviewCard(stability: 20, daysSinceReview: 0.04) // ~1 hour ago
        let reviewed = scheduler.review(card: card, rating: .good, now: now, rng: &rng)
        #expect(reviewed.stability! >= 20)
        #expect(reviewed.state == .review)
    }

    // MARK: - Preview

    @Test func previewOrdersIntervalsAcrossRatings() {
        let learning = scheduler.preview(card: FSRSCard(), now: now)
        #expect(learning[.again]! < learning[.hard]!)
        #expect(learning[.hard]! < learning[.good]!)
        #expect(learning[.good]! < learning[.easy]!)

        let review = scheduler.preview(card: reviewCard(stability: 20, daysSinceReview: 20), now: now)
        #expect(review[.again]! == 600)
        #expect(review[.hard]! <= review[.good]!)
        #expect(review[.good]! < review[.easy]!)
        #expect(review[.hard]! >= FSRSScheduler.secondsPerDay)
    }

    // MARK: - Fuzz

    @Test func fuzzIsDeterministicWithASeededGenerator() {
        var first = SeededRNG(seed: 42)
        var second = SeededRNG(seed: 42)
        let a = scheduler.fuzzedIntervalDays(10, rng: &first)
        let b = scheduler.fuzzedIntervalDays(10, rng: &second)
        #expect(a == b)
    }

    @Test func fuzzStaysInsideTheAnkiRanges() {
        var rng = SeededRNG(seed: 1)
        for _ in 0..<200 {
            let fuzzed = scheduler.fuzzedIntervalDays(10, rng: &rng)
            // delta = 1 + 0.15 * 4.5 + 0.1 * 3 = 1.975
            #expect(fuzzed >= 8)
            #expect(fuzzed <= 12)
            #expect(fuzzed == fuzzed.rounded())
        }
    }

    @Test func shortIntervalsAreNeverFuzzed() {
        var rng = SeededRNG(seed: 1)
        #expect(scheduler.fuzzedIntervalDays(1, rng: &rng) == 1)
        #expect(scheduler.fuzzedIntervalDays(2, rng: &rng) == 2)
    }

    // MARK: - Labels

    @Test func intervalLabelsMatchAnkiStyle() {
        #expect(FSRSIntervalLabel.string(for: 30) == "<1m")
        #expect(FSRSIntervalLabel.string(for: 60) == "1m")
        #expect(FSRSIntervalLabel.string(for: 600) == "10m")
        #expect(FSRSIntervalLabel.string(for: 7_200) == "2h")
        #expect(FSRSIntervalLabel.string(for: FSRSScheduler.secondsPerDay) == "1d")
        #expect(FSRSIntervalLabel.string(for: 3 * FSRSScheduler.secondsPerDay) == "3d")
        #expect(FSRSIntervalLabel.string(for: 45 * FSRSScheduler.secondsPerDay) == "1.5mo")
        #expect(FSRSIntervalLabel.string(for: 2 * 365.25 * FSRSScheduler.secondsPerDay) == "2y")
    }
}

struct LessonSchedulerTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    private func newCandidate(
        _ key: String,
        createdAt: Date = .distantPast
    ) -> LessonCandidate {
        LessonCandidate(key: key, createdAt: createdAt)
    }

    private func learningCandidate(
        _ key: String,
        due: Date,
        introducedAt: Date? = nil
    ) -> LessonCandidate {
        var card = FSRSCard()
        card.state = .learning
        card.stability = 2.3
        card.difficulty = 5
        card.lastReview = due.addingTimeInterval(-600)
        card.due = due
        return LessonCandidate(key: key, fsrs: card, introducedAt: introducedAt)
    }

    private func reviewCandidate(
        _ key: String,
        stability: Double,
        daysSinceReview: Double,
        due: Date
    ) -> LessonCandidate {
        var card = FSRSCard()
        card.state = .review
        card.stability = stability
        card.difficulty = 5
        card.lastReview = now.addingTimeInterval(-daysSinceReview * FSRSScheduler.secondsPerDay)
        card.due = due
        return LessonCandidate(key: key, fsrs: card)
    }

    @Test func learningCardsComeBeforeReviewsAndNewCards() {
        let candidates = [
            newCandidate("新"),
            reviewCandidate("爱", stability: 10, daysSinceReview: 12, due: now),
            learningCandidate("了", due: now.addingTimeInterval(60))
        ]
        #expect(LessonScheduler.nextKey(candidates: candidates, now: now) == "了")
    }

    @Test func learningCardsOutsideLearnAheadWindowWait() {
        let candidates = [
            reviewCandidate("爱", stability: 10, daysSinceReview: 12, due: now),
            learningCandidate("了", due: now.addingTimeInterval(45 * 60))
        ]
        #expect(LessonScheduler.nextKey(candidates: candidates, now: now) == "爱")
    }

    @Test func recentCardsAreNotRepeated() {
        let candidates = [
            reviewCandidate("爱", stability: 10, daysSinceReview: 12, due: now),
            learningCandidate("了", due: now)
        ]
        let picked = LessonScheduler.nextKey(
            candidates: candidates,
            recentKeys: ["了"],
            now: now
        )
        #expect(picked == "爱")
    }

    @Test func mostOverdueReviewComesFirst() {
        let candidates = [
            reviewCandidate("爱", stability: 10, daysSinceReview: 11, due: now),
            reviewCandidate("了", stability: 10, daysSinceReview: 30, due: now)
        ]
        #expect(LessonScheduler.nextKey(candidates: candidates, now: now) == "了")
    }

    @Test func everyFourthCardIsNewWhenBothQueuesHaveCards() {
        let candidates = [
            newCandidate("新"),
            reviewCandidate("爱", stability: 10, daysSinceReview: 12, due: now)
        ]
        #expect(LessonScheduler.nextKey(candidates: candidates, shownCount: 0, now: now) == "爱")
        #expect(LessonScheduler.nextKey(candidates: candidates, shownCount: 3, now: now) == "新")
    }

    @Test func newCardsComeOldestFirst() {
        let candidates = [
            newCandidate("新", createdAt: now.addingTimeInterval(-100)),
            newCandidate("旧", createdAt: now.addingTimeInterval(-5_000))
        ]
        #expect(LessonScheduler.nextKey(candidates: candidates, now: now) == "旧")
    }

    @Test func dailyNewCardCapBlocksFurtherIntroductions() {
        var candidates: [LessonCandidate] = (0..<LessonScheduler.dailyNewCardLimit).map { index in
            learningCandidate(
                "word\(index)",
                due: now.addingTimeInterval(FSRSScheduler.secondsPerDay),
                introducedAt: now
            )
        }
        candidates.append(newCandidate("新"))

        let picked = LessonScheduler.nextKey(candidates: candidates, now: now)
        #expect(picked != "新")

        // One slot left -> the new card is allowed again.
        let underCap = Array(candidates.dropFirst()) // 9 introduced today + the new card
        #expect(LessonScheduler.nextKey(candidates: underCap, now: now) == "新")
    }

    @Test func aheadOfScheduleReviewsFillTheSession() {
        let candidates = [
            reviewCandidate(
                "爱",
                stability: 10,
                daysSinceReview: 2,
                due: now.addingTimeInterval(8 * FSRSScheduler.secondsPerDay)
            ),
            reviewCandidate(
                "了",
                stability: 10,
                daysSinceReview: 8,
                due: now.addingTimeInterval(2 * FSRSScheduler.secondsPerDay)
            )
        ]
        // Neither is due; the one closest to forgetting is used as filler.
        #expect(LessonScheduler.nextKey(candidates: candidates, now: now) == "了")

        // Already-seen filler is skipped while fresh filler remains.
        let picked = LessonScheduler.nextKey(
            candidates: candidates,
            sessionKeys: ["了"],
            now: now
        )
        #expect(picked == "爱")
    }

    @Test func tinyDecksStillReturnACard() {
        let only = [reviewCandidate("爱", stability: 10, daysSinceReview: 1, due: now.addingTimeInterval(9 * FSRSScheduler.secondsPerDay))]
        let picked = LessonScheduler.nextKey(
            candidates: only,
            sessionKeys: ["爱"],
            recentKeys: ["爱"],
            now: now
        )
        #expect(picked == "爱")
    }

    @MainActor
    @Test func queueCountsSplitDueAndNew() throws {
        let schema = Schema([Flashcard.self, ItemProgress.self])
        let configuration = ModelConfiguration(UUID().uuidString, schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: configuration)
        let context = ModelContext(container)

        let dueCard = Flashcard(hanzi: "爱", pinyin: "ài", english: "love")
        let newCard = Flashcard(hanzi: "新", pinyin: "xīn", english: "new")
        context.insert(dueCard)
        context.insert(newCard)

        let progress = ItemProgress(normalizedHanzi: "爱")
        var card = FSRSCard()
        card.state = .review
        card.stability = 5
        card.difficulty = 5
        card.lastReview = now.addingTimeInterval(-6 * FSRSScheduler.secondsPerDay)
        card.due = now.addingTimeInterval(-3_600)
        progress.fsrsCard = card
        context.insert(progress)

        let counts = LessonScheduler.queueCounts(
            cards: [dueCard, newCard],
            progress: [progress],
            now: now
        )
        #expect(counts.due == 1)
        #expect(counts.new == 1)
    }
}
