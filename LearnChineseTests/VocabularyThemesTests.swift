//
//  VocabularyThemesTests.swift
//  LearnChineseTests
//

import Foundation
import SwiftData
import Testing
@testable import LearnChinese

struct VocabularyThemesTests {
    @MainActor
    private func makeContext() throws -> ModelContext {
        let schema = Schema([Flashcard.self, ItemProgress.self, DailyActivity.self])
        let configuration = ModelConfiguration(UUID().uuidString, schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: configuration)
        return ModelContext(container)
    }

    @Test func everyWordBelongsToOneTheme() {
        var owner: [String: String] = [:]
        for theme in VocabularyThemes.all {
            #expect(!theme.hanzi.isEmpty)
            for hanzi in theme.hanzi {
                #expect(owner[hanzi] == nil, "\(hanzi) is in \(owner[hanzi] ?? "") and \(theme.id)")
                owner[hanzi] = theme.id
            }
        }
        #expect(Set(VocabularyThemes.all.map(\.id)).count == VocabularyThemes.all.count)
    }

    @MainActor
    @Test func groupsFollowCatalogOrderAndKeepUnthemedWordsLast() {
        let cards = [
            Flashcard(hanzi: "保修期", pinyin: "bǎo xiū qī", english: "Warranty period"),
            Flashcard(hanzi: "飞机", pinyin: "fēijī", english: "Airplane"),
            Flashcard(hanzi: "投诉", pinyin: "tóusù", english: "Complaint"),
            Flashcard(hanzi: "尴尬", pinyin: "gān gà", english: "Awkward"),
        ]

        let groups = VocabularyThemes.groups(for: cards)

        #expect(groups.map(\.id) == ["shopping", "feelings", "unsorted"])
        #expect(groups[0].cards.map(\.hanzi) == ["投诉", "保修期"])
        #expect(groups.last?.cards.map(\.hanzi) == ["飞机"])
    }

    @MainActor
    @Test func repairSavedMistakesFixesCardsAndRemovesDuplicates() throws {
        let context = try makeContext()
        let rent = Flashcard(hanzi: "组", pinyin: "Zǔ", english: "Rent")
        rent.exampleSentencesJSON = "[]"
        let wine = Flashcard(hanzi: "葡萄酒", pinyin: "pú tao jiǔ", english: "Vine")
        let older = Flashcard(hanzi: "详细", pinyin: "xiáng xì", english: "Detailed", createdAt: .distantPast)
        let newer = Flashcard(hanzi: "详细", pinyin: "xiángxì", english: "Detailed")
        let breve = Flashcard(hanzi: "无法", pinyin: "wú fă", english: "Unable to")
        let group = Flashcard(hanzi: "组", pinyin: "zǔ", english: "Group")
        for card in [rent, wine, older, newer, breve, group] {
            context.insert(card)
        }
        context.insert(ItemProgress(normalizedHanzi: "组", lessonConfirmations: 1))
        try context.save()

        Flashcard.repairSavedMistakes(in: context)
        Flashcard.repairSavedMistakes(in: context)

        let cards = try context.fetch(FetchDescriptor<Flashcard>())
        #expect(cards.filter { $0.hanzi == "详细" }.map(\.pinyin) == ["xiáng xì"])
        #expect(rent.hanzi == "租")
        #expect(rent.pinyin == "zū")
        #expect(rent.exampleSentencesJSON == nil)
        #expect(wine.english == "Wine")
        #expect(breve.pinyin == "wú fǎ")
        #expect(group.hanzi == "组")

        let progress = try context.fetch(FetchDescriptor<ItemProgress>())
        #expect(progress.map(\.normalizedHanzi) == ["租"])
    }
}
