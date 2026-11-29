//
//  DailyVoiceTests.swift
//  LearnChineseTests
//

import Testing
@testable import LearnChinese

struct SpokenChineseTests {
    @Test func dropsChineseAndEnglishPunctuation() {
        #expect(SpokenChinese.forEvaluation("我，今天！吃了苹果？") == "我今天吃了苹果")
        #expect(SpokenChinese.forEvaluation("Hello, 我来了.") == "Hello 我来了")
        #expect(SpokenChinese.forEvaluation("我有2个苹果……") == "我有2个苹果")
    }

    @Test func blankAndPunctuationOnlyAreEmpty() {
        #expect(SpokenChinese.forEvaluation("  。，！？ ") == "")
        #expect(SpokenChinese.forEvaluation("\n\t") == "")
    }
}

struct DailyVoiceEvaluationPolicyTests {
    @Test func scoringIgnoresPunctuationAndSentenceStructure() {
        let prompt = DailyVoicePrompt(
            chinese: "你今天吃了什么？",
            english: "What did you eat today?",
            hskLevel: 2
        )
        let request = DailyVoiceEvaluationPolicy.spokenRequest(
            prompt: prompt,
            transcript: "我，今天吃了米饭。"
        )

        #expect(request?.contains("Ignore punctuation") == true)
        #expect(request?.contains("sentence structure") == true)
        #expect(request?.contains("我今天吃了米饭") == true)
        #expect(request?.contains("我，今天") == false)
        #expect(request?.contains("HSK level: 2") == true)
    }

    @Test func punctuationOnlyAnswerIsNotScored() {
        let prompt = DailyVoicePrompt(chinese: "你好吗？", english: "How are you?", hskLevel: 1)
        #expect(DailyVoiceEvaluationPolicy.spokenRequest(prompt: prompt, transcript: "。。。") == nil)
    }
}

struct DailyVoiceEvaluationTests {
    @Test func mapsFluentAndCouldBeBetter() {
        let fluent = DailyVoiceEvaluation(fluent: true, feedback: "  Clear and easy to follow. ")
        #expect(fluent.verdict == .fluent)
        #expect(fluent.verdict.title == "Sounds fluent")
        #expect(fluent.feedback == "Clear and easy to follow.")

        let rough = DailyVoiceEvaluation(fluent: false, feedback: "   ")
        #expect(rough.verdict == .couldBeBetter)
        #expect(rough.verdict.title == "Could be better")
        #expect(rough.feedback.isEmpty == false)
    }
}

struct DailyVoiceLevelTests {
    @Test func everyHSKLevelHasSpeakingGuidanceAndTopics() {
        for level in HSKRange.levels {
            #expect(DailyVoiceLevel.speakingGuidance(for: level).isEmpty == false)
            #expect(DailyVoiceLevel.topics(for: level).isEmpty == false)
        }
    }

    @Test func outOfRangeLevelsClampToHSKBounds() {
        #expect(DailyVoiceLevel.normalized(0) == HSKRange.levels.lowerBound)
        #expect(DailyVoiceLevel.normalized(9) == HSKRange.levels.upperBound)
        #expect(DailyVoiceLevel.topics(for: 0) == DailyVoiceLevel.topics(for: 1))
        #expect(DailyVoiceLevel.topics(for: 9) == DailyVoiceLevel.topics(for: 6))
    }
}
