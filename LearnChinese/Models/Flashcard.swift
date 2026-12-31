//
//  Flashcard.swift
//  LearnChinese
//

import Foundation
import SwiftData

enum FlashcardKind: String, Codable, CaseIterable, Sendable {
    case vocabulary
    case grammar
}

@Model
final class Flashcard {
    var hanzi: String
    var pinyin: String
    var english: String
    var createdAt: Date
    var exampleChinese: String?
    var exampleEnglish: String?
    var memoryHint: String?
    var memoryHintChinese: String?
    var memoryHintEnglish: String?
    var detailsGeneratedAt: Date?
    @Attribute var kind: String = FlashcardKind.vocabulary.rawValue
    var partOfSpeechJSON: String?
    var characterBreakdownJSON: String?
    var exampleSentencesJSON: String?

    var cardKind: FlashcardKind {
        get { FlashcardKind(rawValue: kind) ?? .vocabulary }
        set { kind = newValue.rawValue }
    }

    init(
        hanzi: String,
        pinyin: String,
        english: String,
        kind: FlashcardKind = .vocabulary,
        createdAt: Date = .now
    ) {
        self.hanzi = hanzi
        self.pinyin = pinyin
        self.english = kind == .vocabulary ? english.capitalizingFirstLetter() : english
        self.kind = kind.rawValue
        self.createdAt = createdAt
    }

    var displayEnglish: String {
        cardKind == .vocabulary ? english.capitalizingFirstLetter() : english
    }

    static func capitalizeStoredVocabularyEnglish(in context: ModelContext) {
        guard let cards = try? context.fetch(FetchDescriptor<Flashcard>()) else { return }
        var didChange = false
        for card in cards where card.cardKind == .vocabulary {
            let capitalized = card.english.capitalizingFirstLetter()
            guard card.english != capitalized else { continue }
            card.english = capitalized
            didChange = true
        }
        if didChange {
            try? context.save()
        }
    }

    /// Older stores never persisted `kind`, so grammar cards reload as vocabulary.
    static func restoreSavedKinds(in context: ModelContext, catalog: HSKCatalog = .bundled) {
        guard let cards = try? context.fetch(FetchDescriptor<Flashcard>()) else { return }
        var didChange = false
        for card in cards where card.cardKind == .vocabulary {
            let fromCatalog = catalog.preferredSavedKind(for: card.hanzi) == .grammar
            guard fromCatalog || looksLikeGrammarDefinition(card.english) else { continue }
            card.cardKind = .grammar
            didChange = true
        }
        if didChange {
            try? context.save()
        }
    }

    /// Fixes saved cards with a wrong character, meaning, or pinyin, and removes duplicate words.
    /// Each repair only matches the old wrong value, so running it again changes nothing.
    static func repairSavedMistakes(in context: ModelContext) {
        guard let cards = try? context.fetch(FetchDescriptor<Flashcard>(sortBy: [SortDescriptor(\.createdAt)])) else { return }
        var didChange = false

        for card in cards {
            if let repair = SavedCardRepair.all.first(where: { $0.matches(card) }) {
                repair.apply(to: card, in: context)
                didChange = true
            }
            let pinyin = PinyinBreveFix.apply(to: card.pinyin)
            if pinyin != card.pinyin {
                card.pinyin = pinyin
                didChange = true
            }
        }

        var seen = Set<String>()
        for card in cards {
            let key = card.kind + "|" + HanziNormalizer.normalize(card.hanzi)
            if seen.insert(key).inserted { continue }
            context.delete(card)
            didChange = true
        }

        if didChange {
            try? context.save()
        }
    }

    /// Clears generated breakdowns and sentences so they are rebuilt for the new word or meaning.
    func clearGeneratedDetails() {
        partOfSpeechJSON = nil
        characterBreakdownJSON = nil
        exampleSentencesJSON = nil
        exampleChinese = nil
        exampleEnglish = nil
        memoryHint = nil
        memoryHintChinese = nil
        memoryHintEnglish = nil
        detailsGeneratedAt = nil
    }

    /// Saved grammar explanations are full sentences. Short glosses stay vocabulary.
    static func looksLikeGrammarDefinition(_ english: String) -> Bool {
        let words = english
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
        return words.count >= 5
    }

    var hasGeneratedDetails: Bool {
        hasGeneratedStudyLexicon && hasGeneratedMemoryHint
    }

    var hasGeneratedSentence: Bool {
        !(exampleChinese?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) &&
        !(exampleEnglish?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    var hasGeneratedMemoryHint: Bool {
        !(memoryHintChinese?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) &&
        !(memoryHintEnglish?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    var hasGeneratedWordSyntax: Bool {
        !partsOfSpeech.isEmpty && !characterBreakdown.isEmpty
    }

    var hasGeneratedExampleSentences: Bool {
        exampleSentences.count >= 5
    }

    var hasGeneratedStudyLexicon: Bool {
        hasGeneratedWordSyntax && hasGeneratedExampleSentences
    }

    var partsOfSpeech: [String] {
        Self.decode([String].self, from: partOfSpeechJSON) ?? []
    }

    var characterBreakdown: [FlashcardCharacterMeaning] {
        Self.decode([FlashcardCharacterMeaning].self, from: characterBreakdownJSON) ?? []
    }

    var exampleSentences: [FlashcardExampleSentence] {
        Self.decode([FlashcardExampleSentence].self, from: exampleSentencesJSON) ?? []
    }

    func applyWordSyntax(_ lexicon: FlashcardStudyLexicon) {
        partOfSpeechJSON = Self.encode(lexicon.partOfSpeech)
        characterBreakdownJSON = Self.encode(lexicon.characters)
        detailsGeneratedAt = .now
    }

    func applyStudyLexicon(_ lexicon: FlashcardStudyLexicon) {
        applyWordSyntax(lexicon)
        applyExampleSentences(lexicon.sentences)
    }

    func applyExampleSentences(_ sentences: [FlashcardExampleSentence]) {
        exampleSentencesJSON = Self.encode(sentences)
        if let first = sentences.first, !first.chinese.isEmpty {
            exampleChinese = first.chinese
            exampleEnglish = first.english
        }
        detailsGeneratedAt = .now
    }

    private static func encode<T: Encodable>(_ value: T) -> String? {
        guard let data = try? JSONEncoder().encode(value) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func decode<T: Decodable>(_ type: T.Type, from json: String?) -> T? {
        guard let json, let data = json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

private struct SavedCardRepair {
    let hanzi: String
    var fromPinyin: String?
    var fromEnglish: String?
    var toHanzi: String?
    var toPinyin: String?
    var toEnglish: String?

    func matches(_ card: Flashcard) -> Bool {
        guard card.hanzi == hanzi, fromPinyin != nil || fromEnglish != nil else { return false }
        if let fromPinyin, card.pinyin != fromPinyin { return false }
        if let fromEnglish, card.english != fromEnglish { return false }
        return true
    }

    func apply(to card: Flashcard, in context: ModelContext) {
        if let toHanzi {
            moveProgress(from: card.hanzi, to: toHanzi, in: context)
            card.hanzi = toHanzi
        }
        if let toPinyin { card.pinyin = toPinyin }
        if let toEnglish { card.english = toEnglish }
        if toHanzi != nil || toEnglish != nil {
            card.clearGeneratedDetails()
        }
    }

    private func moveProgress(from oldHanzi: String, to newHanzi: String, in context: ModelContext) {
        let oldKey = HanziNormalizer.normalize(oldHanzi)
        let newKey = HanziNormalizer.normalize(newHanzi)
        guard let records = try? context.fetch(FetchDescriptor<ItemProgress>()),
              !records.contains(where: { $0.normalizedHanzi == newKey }),
              let record = records.first(where: { $0.normalizedHanzi == oldKey })
        else { return }
        record.normalizedHanzi = newKey
    }

    static let all: [SavedCardRepair] = [
        SavedCardRepair(hanzi: "组", fromPinyin: "Zǔ", toHanzi: "租", toPinyin: "zū"),
        SavedCardRepair(hanzi: "经验", fromEnglish: "To examine", toEnglish: "Experience"),
        SavedCardRepair(hanzi: "葡萄酒", fromEnglish: "Vine", toEnglish: "Wine"),
        SavedCardRepair(hanzi: "精彩", fromEnglish: "Womderful, splendid", toEnglish: "Wonderful, splendid"),
        SavedCardRepair(hanzi: "乘客", fromEnglish: "Passanger", toEnglish: "Passenger"),
        SavedCardRepair(hanzi: "转", fromPinyin: "zhuǎi", toPinyin: "zhuǎn"),
        SavedCardRepair(hanzi: "汗", fromPinyin: "hán", toPinyin: "hàn"),
        SavedCardRepair(hanzi: "教育", fromPinyin: "jiáo yù", toPinyin: "jiào yù"),
        SavedCardRepair(hanzi: "好处", fromPinyin: "hǎo chǔ", toPinyin: "hǎo chu"),
        SavedCardRepair(hanzi: "稍微", fromPinyin: "shāowéi", toPinyin: "shāowēi"),
        SavedCardRepair(hanzi: "信用卡", fromPinyin: "xìnyongkă", toPinyin: "xìnyòngkǎ"),
        SavedCardRepair(hanzi: "刀", fromPinyin: "Dāo", toPinyin: "dāo"),
        SavedCardRepair(hanzi: "迟", fromPinyin: "Chí", toPinyin: "chí"),
        SavedCardRepair(hanzi: "互联网", fromPinyin: "Hù lián wǎng", toPinyin: "hù lián wǎng"),
        SavedCardRepair(hanzi: "文章", fromPinyin: "wenzhang", toPinyin: "wénzhāng"),
        SavedCardRepair(hanzi: "内容", fromPinyin: "neirong", toPinyin: "nèiróng"),
        SavedCardRepair(hanzi: "看法", fromPinyin: "kanfa", toPinyin: "kànfǎ"),
        SavedCardRepair(hanzi: "然而", fromPinyin: "raner", toPinyin: "rán'ér"),
        SavedCardRepair(hanzi: "相同", fromPinyin: "xiangtong", toPinyin: "xiāngtóng"),
        SavedCardRepair(hanzi: "表示", fromPinyin: "biaoshi", toPinyin: "biǎoshì"),
        SavedCardRepair(hanzi: "报道", fromPinyin: "baodao", toPinyin: "bàodào"),
        SavedCardRepair(hanzi: "表格", fromPinyin: "biaoge", toPinyin: "biǎogé"),
        SavedCardRepair(hanzi: "不但", fromPinyin: "budan", toPinyin: "búdàn"),
        SavedCardRepair(hanzi: "材料", fromPinyin: "cailiao", toPinyin: "cáiliào"),
        SavedCardRepair(hanzi: "也许", fromPinyin: "yexu", toPinyin: "yěxǔ"),
        SavedCardRepair(hanzi: "贝壳", fromPinyin: "beike", toPinyin: "bèiké"),
        SavedCardRepair(hanzi: "底部", fromPinyin: "di bu", toPinyin: "dǐ bù"),
        SavedCardRepair(hanzi: "不小心", fromPinyin: "bu xiao xin", toPinyin: "bù xiǎo xīn"),
        SavedCardRepair(hanzi: "难受", fromPinyin: "nánshou", toPinyin: "nánshòu"),
        SavedCardRepair(hanzi: "凉快", fromPinyin: "liangkuai", toPinyin: "liángkuai"),
        SavedCardRepair(hanzi: "交通工具", fromPinyin: "jiaotong gongju", toPinyin: "jiāotōng gōngjù"),
    ]
}

/// The breve vowels (ă) look like third-tone marks (ǎ) but are different characters.
nonisolated enum PinyinBreveFix {
    private static let replacements: [Character: Character] = [
        "ă": "ǎ", "ĕ": "ě", "ĭ": "ǐ", "ŏ": "ǒ", "ŭ": "ǔ",
        "Ă": "Ǎ", "Ĕ": "Ě", "Ĭ": "Ǐ", "Ŏ": "Ǒ", "Ŭ": "Ǔ",
    ]

    static func apply(to pinyin: String) -> String {
        String(pinyin.map { replacements[$0] ?? $0 })
    }
}

extension String {
    func capitalizingFirstLetter() -> String {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return self }
        return first.uppercased() + trimmed.dropFirst()
    }
}
