//
//  VocabStars.swift
//  LearnChinese
//
//  Star ratings derived from a per-word recall score. The first answer of a
//  day moves the score: on-time Good/Easy answers earn points, Hard and Again
//  take some back. Each star is a band of the score, so one bad day costs
//  part of a star instead of wiping the word.
//

import Foundation

enum VocabStars {
    static let pointsPerStar = 24.0
    /// One on-time day above the three-star line, so a single Hard keeps three stars.
    static let maxRecallScore = 84.0

    static let againPoints = -20.0
    static let hardPoints = -6.0
    static let goodPoints = 12.0
    static let easyPoints = 16.0
    /// Successful answers before half the scheduled interval has passed earn this share.
    static let earlyReviewShare = 0.25

    /// A word badly overdue (predicted recall below this) shows one star fewer
    /// until it is reviewed again.
    static let decayRetrievability = 0.80

    /// Mission weighting for words at the star cap.
    static let fullStarsMissionWeight = 0.35

    // Legacy FSRS thresholds, used only to seed the recall score for words
    // reviewed before recall scoring existed.
    static let oneStarStability = 7.0
    static let twoStarStability = 30.0
    static let threeStarStability = 120.0
    static let oneStarReviewDays = 2
    static let twoStarReviewDays = 4
    static let threeStarReviewDays = 6
    static let threeStarMinStreak = 2

    static func scoreChange(for rating: FSRSRating, onTime: Bool) -> Double {
        switch rating {
        case .again: return againPoints
        case .hard: return hardPoints
        case .good: return onTime ? goodPoints : goodPoints * earlyReviewShare
        case .easy: return onTime ? easyPoints : easyPoints * earlyReviewShare
        }
    }

    static func applying(_ rating: FSRSRating, onTime: Bool, to score: Double) -> Double {
        min(max(score + scoreChange(for: rating, onTime: onTime), 0), maxRecallScore)
    }

    static func stars(forScore score: Double) -> Int {
        min(max(Int(score / pointsPerStar), 0), 3)
    }

    static func count(for progress: ItemProgress?, now: Date = .now) -> Int {
        guard let progress else { return 0 }
        let card = progress.fsrsCard
        let retrievability = FSRSScheduler().retrievability(of: card, now: now)
        var result: Int
        if progress.recallScore >= 0 {
            result = stars(forScore: progress.recallScore)
        } else {
            result = count(
                state: card.state,
                stability: card.stability ?? 0,
                retrievability: 1,
                reviewDayCount: progress.reviewDayCount,
                successStreak: card.successStreak
            )
        }
        if result > 0, retrievability < decayRetrievability {
            result -= 1
        }
        return result
    }

    /// Starting score for a word reviewed before recall scoring existed, so
    /// upgrading keeps the stars it already earned.
    static func initialScore(for progress: ItemProgress) -> Double {
        let card = progress.fsrsCard
        let legacyStars = count(
            state: card.state,
            stability: card.stability ?? 0,
            retrievability: 1,
            reviewDayCount: progress.reviewDayCount,
            successStreak: card.successStreak
        )
        return Double(legacyStars) * pointsPerStar
    }

    /// Legacy FSRS-only star rating.
    static func count(
        state: FSRSState,
        stability: Double,
        retrievability: Double,
        reviewDayCount: Int,
        successStreak: Int
    ) -> Int {
        guard state == .review else { return 0 }

        var stars = 0
        if stability >= oneStarStability, reviewDayCount >= oneStarReviewDays {
            stars = 1
        }
        if stars == 1, stability >= twoStarStability, reviewDayCount >= twoStarReviewDays {
            stars = 2
        }
        if stars == 2,
           stability >= threeStarStability,
           reviewDayCount >= threeStarReviewDays,
           successStreak >= threeStarMinStreak {
            stars = 3
        }
        if stars > 0, retrievability < decayRetrievability {
            stars -= 1
        }
        return stars
    }

    static func needsMoreStars(for progress: ItemProgress?, now: Date = .now) -> Bool {
        count(for: progress, now: now) < 3
    }

    /// Daily Mission weighting: favor words with fewer stars and weaker
    /// predicted recall so missions reinforce what needs it most.
    static func missionPickWeight(starCount: Int, retrievability: Double) -> Double {
        if starCount >= 3 { return fullStarsMissionWeight }
        let starWeight = Double(3 - min(max(starCount, 0), 3))
        let urgency = 1.0 + 2.0 * (1.0 - min(max(retrievability, 0), 1))
        return starWeight * urgency
    }
}
