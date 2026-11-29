//
//  DailyVoice.swift
//  LearnChinese
//

import Foundation

nonisolated struct DailyVoicePrompt: Equatable, Sendable {
    var chinese: String
    var english: String
    var hskLevel: Int
}

nonisolated struct DailyVoiceEvaluation: Equatable, Sendable {
    enum Verdict: Equatable, Sendable {
        case fluent
        case couldBeBetter

        var title: String {
            switch self {
            case .fluent: return "Sounds fluent"
            case .couldBeBetter: return "Could be better"
            }
        }
    }

    var verdict: Verdict
    var feedback: String

    init(fluent: Bool, feedback: String) {
        verdict = fluent ? .fluent : .couldBeBetter
        let trimmed = feedback.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            self.feedback = fluent
                ? "A listener would understand you."
                : "Try once more and add one clearer detail."
        } else {
            self.feedback = trimmed
        }
    }
}

nonisolated enum DailyVoiceError: LocalizedError {
    case blankAnswer

    var errorDescription: String? {
        switch self {
        case .blankAnswer:
            return "Couldn't hear any words. Hold the mic and try again."
        }
    }
}

/// Spoken transcripts are scored without punctuation, as a voice message.
nonisolated enum SpokenChinese {
    static func forEvaluation(_ transcript: String) -> String {
        let kept = transcript.unicodeScalars.filter { scalar in
            !CharacterSet.punctuationCharacters.contains(scalar)
                && !CharacterSet.symbols.contains(scalar)
        }
        return String(String.UnicodeScalarView(kept))
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

nonisolated enum DailyVoiceEvaluationPolicy {
    static let instructions = """
    This is a voice message, not an essay. Punctuation was removed before scoring.

    Ignore punctuation completely. Do not mention commas, periods, question marks, or pauses.

    De-emphasize sentence structure. Spoken Mandarin is often short, fragmentary, loosely ordered, or missing particles such as 了, 的, 吗, 吧, and 呢. Do not treat that as a problem when a listener can still understand the answer.

    Mark fluent when the answer fits the prompt and a patient listener would understand it at this HSK level.
    Mark not fluent only when the answer misses the prompt, the meaning is unclear, or the words are wrong enough that a listener would struggle.

    A few words are enough when the prompt is simple. Do not demand full written sentences.
    """

    static func spokenRequest(prompt: DailyVoicePrompt, transcript: String) -> String? {
        let spoken = SpokenChinese.forEvaluation(transcript)
        guard !spoken.isEmpty else { return nil }

        return """
        Judge this spoken Mandarin answer.

        HSK level: \(prompt.hskLevel)
        Prompt (Chinese): \(prompt.chinese)
        Prompt (English): \(prompt.english)
        Spoken answer, punctuation removed: \(spoken)

        \(instructions)

        Return JSON with exactly these keys:
        fluent: boolean. true if it sounds fluent enough for this level. false if it could be better.
        feedback: one or two short friendly English sentences. If fluent, say what worked. If not, give one concrete thing to try next time. Never mention punctuation. Do not critique sentence structure unless the meaning is actually unclear.
        """
    }
}

nonisolated enum DailyVoiceLevel {
    static func normalized(_ level: Int) -> Int {
        min(max(level, HSKRange.levels.lowerBound), HSKRange.levels.upperBound)
    }

    static func speakingGuidance(for level: Int) -> String {
        switch normalized(level) {
        case 1:
            return """
            Ask something a beginner can answer in a few words or one very short sentence.
            Everyday topics only: food, family, time, weather, names, nearby places, likes and dislikes.
            """
        case 2:
            return """
            Ask a simple daily question that needs one or two short spoken sentences.
            Topics like yesterday, weekend plans, transport, shopping, friends, or routines.
            """
        case 3:
            return """
            Ask about a small experience, plan, or reason.
            A spoken answer of one or two sentences is enough. Keep the idea around HSK 3.
            """
        case 4:
            return """
            Ask for a short opinion, comparison, or a past event with one detail.
            A spoken answer of about two sentences is enough.
            """
        case 5:
            return """
            Ask them to explain, narrate, or give simple advice out loud.
            Two or three spoken sentences are enough. Keep it conversational, not an essay.
            """
        default:
            return """
            Ask for a nuanced but still spoken opinion, explanation, or hypothetical.
            Two or three sentences out loud. Conversational Mandarin, not formal writing.
            """
        }
    }

    static func topics(for level: Int) -> [String] {
        switch normalized(level) {
        case 1:
            return [
                "what you like to eat",
                "who is in your family",
                "today's weather",
                "what time you get up",
                "where you live",
                "a drink you want right now",
                "your name and where you are from",
                "something you like"
            ]
        case 2:
            return [
                "what you did yesterday",
                "your plan for the weekend",
                "how you get to work or school",
                "a friend you like spending time with",
                "something small you want to buy",
                "what you usually do in the evening",
                "a place near your home",
                "what you did last weekend"
            ]
        case 3:
            return [
                "a meal you had recently and whether you liked it",
                "a small plan for tomorrow and why",
                "how the weather changed your day",
                "a hobby and how often you do it",
                "a shop you went to and what you bought",
                "something you learned recently",
                "a person you talked with today",
                "what you do when you are tired"
            ]
        case 4:
            return [
                "two ways you could spend this evening",
                "a small problem you solved this week",
                "your opinion of a place you know well",
                "something you want to change about your routine, and why",
                "a time you were late or got turned around",
                "advice for a friend visiting your city",
                "a habit you are trying to build",
                "how a recent conversation went"
            ]
        case 5:
            return [
                "a choice you made and what you gave up",
                "a misunderstanding and how you handled it",
                "advice about learning something new",
                "a day that did not go as planned",
                "city life compared with a smaller place",
                "convincing a friend to try something you enjoy",
                "a change you have noticed nearby",
                "a goal and what is getting in the way"
            ]
        default:
            return [
                "whether phones help or hurt friendships",
                "a complicated plan that has a constraint",
                "unexpected bad news and your next step",
                "a cultural difference you have noticed",
                "two imperfect options and which you would pick",
                "a short story with a turning point",
                "advice about a disagreement at work or school",
                "how your opinion on something changed"
            ]
        }
    }
}
