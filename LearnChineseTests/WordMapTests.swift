import CoreGraphics
import Foundation
import SwiftData
import Testing
import UIKit
@testable import LearnChinese

@MainActor
struct WordMapTests {
    private let airport = [
        WordMap.Word(hanzi: "机场", pinyin: "jī chǎng", english: "Airport"),
        WordMap.Word(hanzi: "飞机", pinyin: "fēi jī", english: "Airplane"),
        WordMap.Word(hanzi: "航班", pinyin: "háng bān", english: "Flight"),
        WordMap.Word(hanzi: "安检", pinyin: "ān jiǎn", english: "Security check"),
        WordMap.Word(hanzi: "起飞", pinyin: "qǐ fēi", english: "Take off")
    ]

    @Test func validatesPathsAgainstSavedWords() throws {
        let map = try #require(WordMap(prompt: "Flying", vocabulary: airport, paths: [
            ["机场", "航班", "起飞"], ["机场", "安检"], ["机场", "航班", "机场"],
            ["陌生", "飞机"], ["安检", "飞机"], ["机场"]
        ]))
        #expect(map.nodes.map(\.id) == ["机场", "航班", "安检", "起飞"])
        #expect(map.nodes.map(\.depth) == [1, 2, 2, 3])
        #expect(map.nodes.last?.parent == "航班")
        #expect(WordMap(prompt: "Trip", vocabulary: airport, paths: [["行李"]]) == nil)
    }

    private var travelCards: [Flashcard] {
        var cards = airport.map { Flashcard(hanzi: $0.hanzi, pinyin: $0.pinyin, english: $0.english) }
        for key in ["护照", "签证", "值机", "超重", "广播", "出发", "到达", "乘坐", "乘客", "证件"] {
            cards.append(Flashcard(hanzi: key, pinyin: "local", english: "saved"))
        }
        return cards
    }

    @Test func offlineAirportPromptUsesSavedVocabularyAndThemeNeighbors() async throws {
        var cards = travelCards
        cards.append(Flashcard(hanzi: "等", pinyin: "děng", english: "wait"))
        cards.append(Flashcard(hanzi: "机场", pinyin: "", english: "duplicate"))
        cards.append(Flashcard(hanzi: "在", pinyin: "", english: "airport", kind: .grammar))
        cards.append(Flashcard(hanzi: "猫", pinyin: "māo", english: "cat"))
        let map = try await WordMapBuilder.generate(
            prompt: "on the airport, waiting for plane", cards: cards, useAI: false
        )
        let ids = Set(map.nodes.map(\.id))
        #expect((8...16).contains(ids.count))
        #expect(ids.isSuperset(of: ["机场", "飞机", "航班", "安检", "等"]))
        #expect(ids.isDisjoint(with: ["猫", "在"]))
        #expect(map.nodes.contains { $0.depth > 1 })
        #expect(WordMapBuilder.localBranches(prompt: "volcano", words: airport).isEmpty)
    }

    @Test func tooFewDistinctCardsStopsBeforeSelection() async throws {
        var cards = Array(travelCards.prefix(7))
        cards.append(Flashcard(hanzi: "机场", pinyin: "", english: "duplicate"))
        cards.append(Flashcard(hanzi: "在", pinyin: "", english: "grammar", kind: .grammar))
        do {
            _ = try await WordMapBuilder.generate(prompt: "travel", cards: cards, useAI: true) { _, _ in
                Issue.record("Unexpected AI request")
                return []
            }
            Issue.record("Should not create an undersized map")
        } catch WordMapBuilder.Failure.insufficientVocabulary(let missing) {
            #expect(missing == 1)
        }
    }

    @Test func twoValidSuggestionsBecomeEightSavedWordsInOneCall() async throws {
        let cards = travelCards
        var calls = 0
        let map = try await WordMapBuilder.generate(prompt: "waiting", cards: cards, useAI: true) { prompt, keys in
            calls += 1
            #expect(prompt == "waiting")
            #expect(Set(keys) == Set(cards.map(\.hanzi)))
            return [["机场", "航班", "机场"], ["航班", "不存在"]]
        }
        #expect(calls == 1)
        let ids = Set(map.nodes.map(\.id))
        #expect(ids.count == 8)
        #expect(ids.isSubset(of: Set(cards.map(\.hanzi))))
        #expect(map.nodes.first { $0.id == "机场" }?.word.english == "Airport")
        #expect(map.nodes.first { $0.id == "航班" }?.parent == "机场")
    }

    @Test func respectsSceneSizeAndCapsOversizedSelections() async throws {
        let cards = travelCards + ["通知", "行李", "箱子", "托运", "费用"].map {
            Flashcard(hanzi: $0, pinyin: "local", english: "saved")
        }
        let keys = cards.map(\.hanzi)
        for count in [8, 10, 12, 14, 16, 20] {
            let selected = Array(keys.prefix(count))
            let map = try await WordMapBuilder.generate(prompt: "fly", cards: cards, useAI: true) { _, _ in
                [selected]
            }
            #expect(map.nodes.count == min(count, 16))
            #expect(Set(map.nodes.map(\.id)).isSubset(of: Set(selected)))
        }
    }

    @Test func recoversFlatAndOversizedBranchesWithoutLosingWords() async throws {
        let cards = travelCards
        let keys = cards.map(\.hanzi)
        for groups in [[keys], keys.map { [$0] }] {
            let map = try await WordMapBuilder.generate(prompt: "fly", cards: cards, useAI: true) { _, _ in groups }
            #expect(Set(map.nodes.map(\.id)) == Set(keys))
            #expect(map.nodes.contains { $0.depth == 3 })
        }
    }

    @Test func wordTapsIgnoreSmallPansEvenWhenTheFingerReturns() {
        let start = Date.now
        var guardState = MapTapGuard()
        guardState.track(translation: CGSize(width: 1, height: 2), now: start)
        #expect(guardState.acceptsTap(now: start))
        guardState.track(translation: CGSize(width: -3, height: 3), now: start)
        guardState.track(translation: .zero, now: start.addingTimeInterval(0.05))
        #expect(!guardState.acceptsTap(now: start.addingTimeInterval(0.08)))
        #expect(guardState.acceptsTap(now: start.addingTimeInterval(0.2)))
    }

    @Test func stoppingMomentumAndPinchingDoNotSelectWords() {
        let start = Date.now
        var guardState = MapTapGuard()
        guardState.track(translation: .zero, stoppedGlide: true, now: start)
        guardState.track(translation: CGSize(width: 5, height: 0), now: start)
        #expect(!guardState.acceptsTap(now: start.addingTimeInterval(0.25)))
        #expect(guardState.acceptsTap(now: start.addingTimeInterval(0.4)))
        guardState.suppressTap(now: start.addingTimeInterval(1))
        #expect(!guardState.acceptsTap(now: start.addingTimeInterval(1.05)))
        #expect(guardState.acceptsTap(now: start.addingTimeInterval(1.2)))
    }

    @Test func momentumDeceleratesInReleaseDirectionAndStops() throws {
        #expect(MapGlide(velocity: CGSize(width: 10, height: -20)) == nil)
        let flick = try #require(MapGlide(velocity: CGSize(width: 500, height: -1000)))
        #expect(flick.travel(after: 0) == .zero)
        let halfway = flick.travel(after: MapGlide.duration / 2)
        let end = flick.travel(after: MapGlide.duration)
        #expect(halfway.width > end.width / 2 && halfway.width < end.width)
        #expect(halfway.height == -2 * halfway.width)
        #expect(flick.travel(after: 5) == end)
        let fast = try #require(MapGlide(velocity: CGSize(width: 6_000, height: 8_000)))
        let travel = fast.travel(after: 1)
        #expect(hypot(travel.width, travel.height) <= 300)
    }

    @Test func freshMapsMixCurvesAndPreserveTheirGeometryWhenReopened() throws {
        let words = WordMap.vocabulary(travelCards)
        let keys = words.map(\.hanzi)
        var paths = [[String]]()
        for i in stride(from: 0, to: keys.count, by: 4) {
            paths.append(Array(keys[i...].prefix(3)))
            if i + 3 < keys.count { paths.append([keys[i], keys[i + 3]]) }
        }
        for iteration in 0..<24 {
            let layout = WordMap.Layout.allCases[iteration % WordMap.Layout.allCases.count]
            let map = try #require(WordMap(prompt: "Airport", vocabulary: words, paths: paths, layout: layout))
            #expect(map.nodes.count == words.count)
            let bends = map.nodes.compactMap(\.bend)
            #expect(bends.contains(0))
            #expect(bends.contains { $0 < 0 })
            #expect(bends.contains { $0 > 0 })
            for pinyin in [false, true] {
                for english in [false, true] {
                    let bubbles = WordMap.Bubbles(showPinyin: pinyin, showEnglish: english)
                    let bounds = bubbles.bounds(of: map)
                    var frames = [WordMap.root]
                    for node in map.nodes {
                        let frame = bubbles.frame(for: node)
                        #expect(bounds.insetBy(dx: -0.01, dy: -0.01).contains(frame))
                        #expect(!frames.contains { $0.intersects(frame) })
                        frames.append(frame)
                        let parent = map.nodes.first { $0.id == node.parent }.map { bubbles.frame(for: $0) } ?? WordMap.root
                        if layout == .leftToRight { #expect(frame.minX > parent.maxX) }
                        if layout == .topToBottom { #expect(frame.minY > parent.maxY) }
                    }
                }
            }
            let data = try JSONEncoder().encode(map)
            #expect(try JSONDecoder().decode(WordMap.self, from: data) == map)
        }
    }

    @Test func oldJournalMapsWithoutBendsStillOpen() throws {
        let map = try #require(WordMap(prompt: "Airport", vocabulary: airport, paths: [["航班", "起飞"]]))
        let data = try JSONEncoder().encode(map.nodes)
        var nodes = try #require(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        for i in nodes.indices { nodes[i].removeValue(forKey: "bend") }
        let legacy = try JSONSerialization.data(withJSONObject: ["prompt": map.prompt, "nodes": nodes])
        let restored = try JSONDecoder().decode(WordMap.self, from: legacy)
        #expect(restored.layout == nil)
        #expect(restored.nodes.map(\.id) == ["航班", "起飞"])
        #expect(restored.nodes.allSatisfy { $0.bend == nil })
    }

    @Test func labelsStayClearAcrossBranches() throws {
        let keys = (0..<24).map { "很长的词语\($0)" }
        let vocabulary = keys.map { WordMap.Word(hanzi: $0, pinyin: "a", english: "a") }
        var paths = [[String]]()
        for i in stride(from: 0, to: keys.count, by: 4) {
            paths.append([keys[i], keys[i + 1], keys[i + 2]])
            paths.append([keys[i], keys[i + 3]])
        }
        let map = try #require(WordMap(prompt: "Test", vocabulary: vocabulary, paths: paths))
        #expect(map.nodes.count == 24)
        var frames = [WordMap.root]
        for node in map.nodes {
            #expect(!frames.contains { $0.intersects(node.frame) })
            frames.append(node.frame)
        }
    }

    @Test func matchesRepeatedWordsAndOptionalHanziAtUTF16Offsets() {
        let matcher = MapWordMatcher(words: ["飞", "飞机", "机场", "没（有）"])
        let text = "✈️我没有飞机。\n飞机在机场。没"
        let matches = matcher.matches(in: text)
        #expect(matches.map(\.word) == ["没（有）", "飞机", "飞机", "机场", "没（有）"])
        #expect(matches.map { (text as NSString).substring(with: $0.range) } == ["没有", "飞机", "飞机", "机场", "没"])
    }

    @Test func journalKeepsHighlightedWordsTogetherAcrossEditsAndResizing() throws {
        let view = JournalTextView(frame: CGRect(x: 0, y: 0, width: 132, height: 400), textContainer: nil)
        view.font = .systemFont(ofSize: 20)
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        let matcher = MapWordMatcher(words: ["飞机场", "登机口", "机场"])

        for text in ["今天我来到飞机场等待登机口开放", "✈️我来到飞机场\n走到了登机口", "今天我在机场机场机场"] {
            view.text = text
            let matches = matcher.matches(in: text)
            view.show(matches, animated: false)
            for width: CGFloat in [132, 155, 182, 122] {
                view.frame.size.width = width
                view.layoutIfNeeded()
                for match in matches {
                    let first = try #require(view.position(from: view.beginningOfDocument, offset: match.range.location))
                    let last = try #require(view.position(from: first, offset: match.range.length - 1))
                    #expect(view.caretRect(for: first).minY == view.caretRect(for: last).minY)
                }
                #expect(view.text == text)
            }
        }
    }

    @Test func completingAWordMovesTheUnderlineWithItAndDeletingClearsIt() throws {
        let view = JournalTextView(frame: CGRect(x: 0, y: 0, width: 132, height: 300), textContainer: nil)
        view.font = .systemFont(ofSize: 20)
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        let matcher = MapWordMatcher(words: ["飞机场"])
        view.text = "今天我来到飞"
        view.layoutIfNeeded()
        view.selectedRange = NSRange(location: 6, length: 0)
        view.insertText("机场")
        view.layoutIfNeeded()
        view.show(matcher.matches(in: view.text), animated: true)
        view.layoutIfNeeded()
        let marks = view.layer.sublayers?.compactMap { $0 as? CAShapeLayer } ?? []
        #expect(marks.count == 1)
        let stroke = try #require(marks.first?.path?.boundingBoxOfPath)
        let start = try #require(view.position(from: view.beginningOfDocument, offset: 5))
        #expect(stroke.minY > view.caretRect(for: start).midY)
        #expect(stroke.width > 50)
        #expect(view.selectedRange == NSRange(location: 8, length: 0))
        view.deleteBackward()
        view.show(matcher.matches(in: view.text), animated: false)
        view.layoutIfNeeded()
        #expect(view.text == "今天我来到飞机")
        #expect(marks.first?.superlayer == nil)
    }

    @Test func sheetShowsThreeDistinctTranslatedExamplesFromLocalCards() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let store = try ModelContainer(for: Flashcard.self, configurations: config)
        let flight = Flashcard(hanzi: "航班", pinyin: "háng bān", english: "flight")
        let examples = [
            ("航班取消了。", "The flight was canceled."),
            ("航班取消了。", "Duplicate"),
            ("下一趟航班呢？", "  "),
            ("飞机到了。", "The plane arrived."),
            ("你的航班几点起飞？", "When does your flight leave?")
        ]
        flight.applyExampleSentences(examples.map {
            FlashcardExampleSentence(tokens: [.init(hanzi: $0.0, pinyin: "")], english: $0.1)
        })
        let delay = Flashcard(hanzi: "延误", pinyin: "yán wù", english: "delay")
        delay.exampleChinese = "我的航班延误了。"
        delay.exampleEnglish = "My flight was delayed."
        store.mainContext.insert(flight)
        store.mainContext.insert(delay)
        try store.mainContext.save()
        let context = ModelContext(store)
        let results = try MapExample.load(for: "航班", in: context)
        #expect(results.map(\.english) == ["The flight was canceled.", "When does your flight leave?", "My flight was delayed."])
        #expect(try MapExample.load(for: "签证", in: context).isEmpty)
        #expect(try MapExample.load(for: "延误", in: context).count == 1)
    }

    @Test func journalRestoresSnapshotWithoutDeck() throws {
        let map = try #require(WordMap(prompt: "At the airport", vocabulary: airport, paths: [["飞机", "起飞"]]))
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let store = try ModelContainer(for: MapJournalEntry.self, configurations: config)
        let date = Date(timeIntervalSince1970: 1000)
        let text = "  我的飞机\n起飞了！"
        let entry = try MapJournalEntry(map: map, text: text, date: date)
        store.mainContext.insert(entry)
        try store.mainContext.save()
        let context = ModelContext(store)
        let restored = try #require(context.fetch(FetchDescriptor<MapJournalEntry>()).first)
        #expect(restored.date == date)
        #expect(restored.text == text)
        #expect(restored.map == map)
    }
}
