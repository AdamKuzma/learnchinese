//
//  FSRS.swift
//  LearnChinese
//
//  A self-contained implementation of the FSRS-6 spaced repetition algorithm
//  (Free Spaced Repetition Scheduler) with Anki-style learning steps and
//  interval fuzz. No SwiftData or UI dependencies.
//

import Foundation

enum FSRSRating: Int, CaseIterable, Codable, Sendable, Identifiable {
    case again = 1
    case hard = 2
    case good = 3
    case easy = 4

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .again: return "Again"
        case .hard: return "Hard"
        case .good: return "Good"
        case .easy: return "Easy"
        }
    }

    var isSuccess: Bool { self != .again }
}

enum FSRSState: String, Codable, Sendable {
    case new
    case learning
    case review
    case relearning
}

/// The scheduling state for a single item. Value type so it is easy to test
/// and to bridge in and out of SwiftData.
struct FSRSCard: Equatable, Sendable {
    var state: FSRSState = .new
    /// Index into the learning/relearning steps while in a step state.
    var step: Int = 0
    /// Memory stability in days. `nil` until the first review.
    var stability: Double?
    /// Memory difficulty, 1...10. `nil` until the first review.
    var difficulty: Double?
    var due: Date?
    var lastReview: Date?
    var reps: Int = 0
    var lapses: Int = 0
    /// Consecutive non-Again reviews. Resets to 0 on Again.
    var successStreak: Int = 0
}

struct FSRSParameters: Sendable {
    /// The 21 FSRS-6 weights w0...w20.
    var weights: [Double]
    var desiredRetention: Double
    var maximumIntervalDays: Double
    /// Intra-day steps (seconds) a new card walks through before graduating.
    var learningSteps: [TimeInterval]
    /// Intra-day steps (seconds) a lapsed card walks through before returning to review.
    var relearningSteps: [TimeInterval]

    static let `default` = FSRSParameters(
        weights: [
            0.212, 1.2931, 2.3065, 8.2956, 6.4133, 0.8334, 3.0194, 0.001,
            1.8722, 0.1666, 0.796, 1.4835, 0.0614, 0.2629, 1.6483, 0.6014,
            1.8729, 0.5425, 0.0912, 0.0658, 0.1542
        ],
        desiredRetention: 0.9,
        maximumIntervalDays: 36_500,
        learningSteps: [60, 600],
        relearningSteps: [600]
    )
}

struct FSRSScheduler: Sendable {
    var parameters: FSRSParameters

    static let secondsPerDay: TimeInterval = 86_400
    static let minimumStability = 0.001

    init(parameters: FSRSParameters = .default) {
        self.parameters = parameters
    }

    private var w: [Double] { parameters.weights }
    private var decay: Double { -w[20] }
    private var factor: Double { pow(0.9, 1.0 / decay) - 1.0 }

    // MARK: - Memory model

    /// Probability of recall after `elapsedDays` for a memory with `stability`.
    func retrievability(elapsedDays: Double, stability: Double) -> Double {
        guard stability > 0 else { return 0 }
        return pow(1.0 + factor * max(0, elapsedDays) / stability, decay)
    }

    func retrievability(of card: FSRSCard, now: Date) -> Double {
        guard let stability = card.stability, let lastReview = card.lastReview else { return 0 }
        let elapsed = max(0, now.timeIntervalSince(lastReview) / Self.secondsPerDay)
        return retrievability(elapsedDays: elapsed, stability: stability)
    }

    /// Interval (whole days) at which retrievability decays to the desired retention.
    func nextIntervalDays(stability: Double) -> Double {
        let raw = stability / factor * (pow(parameters.desiredRetention, 1.0 / decay) - 1.0)
        return min(max(raw.rounded(), 1), parameters.maximumIntervalDays)
    }

    func initialStability(for rating: FSRSRating) -> Double {
        max(w[rating.rawValue - 1], Self.minimumStability)
    }

    func initialDifficulty(for rating: FSRSRating) -> Double {
        clampDifficulty(w[4] - exp(w[5] * Double(rating.rawValue - 1)) + 1.0)
    }

    func nextDifficulty(_ difficulty: Double, rating: FSRSRating) -> Double {
        let delta = -w[6] * Double(rating.rawValue - 3)
        let damped = difficulty + (10.0 - difficulty) * delta / 9.0
        let reverted = w[7] * initialDifficulty(for: .easy) + (1.0 - w[7]) * damped
        return clampDifficulty(reverted)
    }

    func nextRecallStability(
        difficulty: Double,
        stability: Double,
        retrievability: Double,
        rating: FSRSRating
    ) -> Double {
        let hardPenalty = rating == .hard ? w[15] : 1.0
        let easyBonus = rating == .easy ? w[16] : 1.0
        let growth = exp(w[8])
            * (11.0 - difficulty)
            * pow(stability, -w[9])
            * (exp((1.0 - retrievability) * w[10]) - 1.0)
        return clampStability(stability * (1.0 + growth * hardPenalty * easyBonus))
    }

    func nextForgetStability(
        difficulty: Double,
        stability: Double,
        retrievability: Double
    ) -> Double {
        let longTerm = w[11]
            * pow(difficulty, -w[12])
            * (pow(stability + 1.0, w[13]) - 1.0)
            * exp((1.0 - retrievability) * w[14])
        let shortTermCap = stability / exp(w[17] * w[18])
        return clampStability(min(longTerm, shortTermCap))
    }

    /// Stability update for a same-day (short-term) review.
    func shortTermStability(_ stability: Double, rating: FSRSRating) -> Double {
        var increase = exp(w[17] * (Double(rating.rawValue) - 3.0 + w[18]))
            * pow(stability, -w[19])
        if rating == .good || rating == .easy {
            increase = max(increase, 1.0)
        }
        return clampStability(stability * increase)
    }

    // MARK: - Scheduling

    func review(card: FSRSCard, rating: FSRSRating, now: Date = .now) -> FSRSCard {
        var rng = SystemRandomNumberGenerator()
        return review(card: card, rating: rating, now: now, rng: &rng)
    }

    func review<R: RandomNumberGenerator>(
        card: FSRSCard,
        rating: FSRSRating,
        now: Date,
        rng: inout R
    ) -> FSRSCard {
        var outcome = scheduleOutcome(for: card, rating: rating, now: now)
        if outcome.isDayInterval {
            let days = fuzzedIntervalDays(outcome.interval / Self.secondsPerDay, rng: &rng)
            outcome.interval = days * Self.secondsPerDay
        }
        var next = outcome.card
        next.due = now.addingTimeInterval(outcome.interval)
        next.lastReview = now
        return next
    }

    /// Unfuzzed next interval for every rating, with Hard <= Good < Easy
    /// enforced across day-based intervals. Used for button labels.
    func preview(card: FSRSCard, now: Date = .now) -> [FSRSRating: TimeInterval] {
        var intervals: [FSRSRating: TimeInterval] = [:]
        var isDay: [FSRSRating: Bool] = [:]
        for rating in FSRSRating.allCases {
            let outcome = scheduleOutcome(for: card, rating: rating, now: now)
            intervals[rating] = outcome.interval
            isDay[rating] = outcome.isDayInterval
        }
        let day = Self.secondsPerDay
        if isDay[.hard] == true, isDay[.good] == true,
           let hard = intervals[.hard], let good = intervals[.good] {
            intervals[.hard] = min(hard, good)
            intervals[.good] = max(good, min(hard, good) + day)
        }
        if isDay[.good] == true, isDay[.easy] == true,
           let good = intervals[.good], let easy = intervals[.easy] {
            intervals[.easy] = max(easy, good + day)
        }
        return intervals
    }

    // MARK: - Internals

    private struct Outcome {
        var card: FSRSCard
        var interval: TimeInterval
        var isDayInterval: Bool
    }

    private func scheduleOutcome(for card: FSRSCard, rating: FSRSRating, now: Date) -> Outcome {
        var next = card
        next.reps += 1
        if rating == .again {
            if card.state == .review {
                next.lapses += 1
            }
            next.successStreak = 0
        } else {
            next.successStreak += 1
        }

        let daysSinceLast = card.lastReview.map {
            max(0, now.timeIntervalSince($0) / Self.secondsPerDay)
        }

        // Memory state update.
        if let stability = card.stability, let difficulty = card.difficulty, card.state != .new {
            if let daysSinceLast, daysSinceLast < 1 {
                next.stability = shortTermStability(stability, rating: rating)
            } else {
                let r = retrievability(elapsedDays: daysSinceLast ?? 0, stability: stability)
                if rating == .again {
                    next.stability = nextForgetStability(
                        difficulty: difficulty,
                        stability: stability,
                        retrievability: r
                    )
                } else {
                    next.stability = nextRecallStability(
                        difficulty: difficulty,
                        stability: stability,
                        retrievability: r,
                        rating: rating
                    )
                }
            }
            next.difficulty = nextDifficulty(difficulty, rating: rating)
        } else {
            next.stability = initialStability(for: rating)
            next.difficulty = initialDifficulty(for: rating)
        }

        // Interval and state transition.
        switch card.state {
        case .new, .learning:
            return stepOutcome(
                next,
                rating: rating,
                steps: parameters.learningSteps,
                currentStep: card.state == .new ? 0 : card.step,
                stepState: .learning
            )
        case .relearning:
            return stepOutcome(
                next,
                rating: rating,
                steps: parameters.relearningSteps,
                currentStep: card.step,
                stepState: .relearning
            )
        case .review:
            if rating == .again, !parameters.relearningSteps.isEmpty {
                next.state = .relearning
                next.step = 0
                return Outcome(
                    card: next,
                    interval: parameters.relearningSteps[0],
                    isDayInterval: false
                )
            }
            next.state = .review
            next.step = 0
            return dayOutcome(next)
        }
    }

    private func stepOutcome(
        _ next: FSRSCard,
        rating: FSRSRating,
        steps: [TimeInterval],
        currentStep: Int,
        stepState: FSRSState
    ) -> Outcome {
        var card = next
        if steps.isEmpty || (currentStep >= steps.count && rating.isSuccess) {
            card.state = .review
            card.step = 0
            return dayOutcome(card)
        }

        switch rating {
        case .again:
            card.state = stepState
            card.step = 0
            return Outcome(card: card, interval: steps[0], isDayInterval: false)
        case .hard:
            card.state = stepState
            card.step = currentStep
            let interval: TimeInterval
            if currentStep == 0, steps.count == 1 {
                interval = steps[0] * 1.5
            } else if currentStep == 0, steps.count >= 2 {
                interval = (steps[0] + steps[1]) / 2.0
            } else {
                interval = steps[min(currentStep, steps.count - 1)]
            }
            return Outcome(card: card, interval: interval, isDayInterval: false)
        case .good:
            if currentStep + 1 >= steps.count {
                card.state = .review
                card.step = 0
                return dayOutcome(card)
            }
            card.state = stepState
            card.step = currentStep + 1
            return Outcome(card: card, interval: steps[card.step], isDayInterval: false)
        case .easy:
            card.state = .review
            card.step = 0
            return dayOutcome(card)
        }
    }

    private func dayOutcome(_ card: FSRSCard) -> Outcome {
        let days = nextIntervalDays(stability: card.stability ?? Self.minimumStability)
        return Outcome(card: card, interval: days * Self.secondsPerDay, isDayInterval: true)
    }

    // MARK: - Fuzz

    /// Anki-style interval fuzz. Intervals under 2.5 days are left untouched.
    func fuzzedIntervalDays<R: RandomNumberGenerator>(_ days: Double, rng: inout R) -> Double {
        guard days >= 2.5 else { return days }
        let ranges: [(start: Double, end: Double, factor: Double)] = [
            (2.5, 7.0, 0.15),
            (7.0, 20.0, 0.10),
            (20.0, .infinity, 0.05)
        ]
        var delta = 1.0
        for range in ranges {
            delta += range.factor * max(0, min(days, range.end) - range.start)
        }
        var minDays = (days - delta).rounded()
        var maxDays = (days + delta).rounded()
        minDays = max(2, minDays)
        maxDays = min(maxDays, parameters.maximumIntervalDays)
        minDays = min(minDays, maxDays)
        let fuzzed = Double.random(in: minDays...maxDays, using: &rng).rounded()
        return min(max(fuzzed, minDays), maxDays)
    }

    // MARK: - Clamps

    private func clampDifficulty(_ value: Double) -> Double {
        min(max(value, 1.0), 10.0)
    }

    private func clampStability(_ value: Double) -> Double {
        max(value, Self.minimumStability)
    }
}

/// Compact Anki-style labels for next-review intervals: "1m", "10m", "3d", "1.5mo".
enum FSRSIntervalLabel {
    static func string(for interval: TimeInterval) -> String {
        let minute: TimeInterval = 60
        let hour: TimeInterval = 3_600
        let day = FSRSScheduler.secondsPerDay
        let month = day * 30.44
        let year = day * 365.25

        if interval < minute { return "<1m" }
        if interval < hour { return "\(Int((interval / minute).rounded()))m" }
        if interval < day { return "\(Int((interval / hour).rounded()))h" }
        if interval < month { return "\(Int((interval / day).rounded()))d" }
        if interval < year { return trimmed(interval / month) + "mo" }
        return trimmed(interval / year) + "y"
    }

    private static func trimmed(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded == rounded.rounded() {
            return String(Int(rounded))
        }
        return String(format: "%.1f", rounded)
    }
}
