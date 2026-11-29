//
//  MasteryCriteria.swift
//  LearnChinese
//

import Foundation

enum LearningStatus: String, Equatable, Sendable, CaseIterable {
    case notLearned
    case learning
    case mastered

    var title: String {
        switch self {
        case .notLearned: return "New"
        case .learning: return "Learning"
        case .mastered: return "Mastered"
        }
    }
}

enum MasteryCriteria {
    /// A word is mastered once it reaches the full FSRS-based star rating.
    static let requiredStars = 3

    static func status(
        hasFlashcard: Bool,
        starCount: Int
    ) -> LearningStatus {
        guard hasFlashcard else { return .notLearned }
        return starCount >= requiredStars ? .mastered : .learning
    }
}
