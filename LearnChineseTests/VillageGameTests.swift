//
//  VillageGameTests.swift
//  LearnChineseTests
//
//  The village game, checked without a screen: the vocabulary, the story from first quest to last,
//  and the maps the player walks on.
//

import Foundation
import Testing
import UIKit
@testable import LearnChinese

@MainActor
struct VillageGameTests {
    // MARK: - Vocabulary

    @Test func teachesTheSixtyEightWordsOnTheList() {
        #expect(VillageVocabulary.all.count == 68)
        #expect(Set(VillageVocabulary.all.map(\.hanzi)).count == 68)

        let sizes = VillageWordCategory.allCases.map { VillageVocabulary.words(in: $0).count }
        #expect(sizes == [5, 7, 8, 6, 8, 9, 9, 16])

        for word in VillageVocabulary.all {
            #expect(!word.pinyin.isEmpty && !word.english.isEmpty, "\(word.hanzi) is missing a reading or meaning")
        }
    }

    @Test func findsVocabularyInsideSentences() {
        let found = VillageVocabulary.words(in: "水电费由房客自己付，卫生间很干净。").map(\.hanzi)
        #expect(found == ["水电费", "房客", "卫生间", "干净"])
        #expect(VillageVocabulary.words(in: "你好！").isEmpty)
    }

    @Test func everyQuestNamesFourWordsFromTheList() {
        #expect(VillageQuests.all.map(\.number) == Array(1...10))
        for quest in VillageQuests.all {
            #expect(quest.words.count == 4)
            for hanzi in quest.words {
                #expect(VillageVocabulary.word(hanzi) != nil, "quest \(quest.number) names \(hanzi), which is not on the list")
            }
        }
        let flags = VillageQuests.all.flatMap { $0.objectives.map(\.flag) }
        #expect(Set(flags) == Set(VillageFlag.allCases), "every flag should be a step of exactly one quest")
        #expect(flags.count == VillageFlag.allCases.count)
    }

    // MARK: - Playing the whole story

    @Test(arguments: [VillageApartment.a, .b], [false, true])
    func theGameCanBeFinished(renting apartment: VillageApartment, picksLast: Bool) {
        var bot = VillageBot(session: VillageSession(), preferred: apartment, picksLast: picksLast)
        let finished = bot.play()
        let state = bot.session.state

        #expect(finished)
        #expect(bot.problems.isEmpty, "\(bot.problems)")
        #expect(state.quest == VillageQuests.count + 1)
        #expect(state.finished && state.endingSeen)
        #expect(state.apartment == apartment)
        #expect(state.home == apartment)
        #expect(state.furnished)
        #expect(state.flags == Set(VillageFlag.allCases))
        #expect(!bot.session.isBusy)
        #expect(state.mistakes.isEmpty)

        let missing = VillageVocabulary.all.map(\.hanzi).filter { !state.learned.contains($0) }
        #expect(missing.isEmpty, "the story never used: \(missing)")
        #expect(state.learned.count == 68)
    }

    @Test(arguments: VillageApartment.allCases)
    func eachQuestTeachesItsOwnWords(renting apartment: VillageApartment) {
        var bot = VillageBot(session: VillageSession(), preferred: apartment)
        for quest in VillageQuests.all {
            let reached = bot.play(untilQuest: quest.number + 1)
            #expect(reached, "\(bot.problems)")
            let learned = bot.session.state.learned
            let missing = quest.words.filter { !learned.contains($0) }
            #expect(missing.isEmpty, "quest \(quest.number) ended without teaching \(missing)")
        }
    }

    @Test func negotiatingChangesTheContract() {
        var haggler = VillageBot(session: VillageSession(), preferred: .a, picksLast: true)
        haggler.play(untilQuest: 8)
        #expect(haggler.session.state.rent == 1600)
        #expect(haggler.session.state.deposit == 1600)

        var polite = VillageBot(session: VillageSession(), preferred: .a)
        polite.play(untilQuest: 8)
        #expect(polite.session.state.rent == 1700)

        var strict = VillageBot(session: VillageSession(), preferred: .b, picksLast: true)
        strict.play(untilQuest: 8)
        #expect(strict.session.state.rent == 3200)
        #expect(strict.session.state.deposit == 6400)
        #expect(strict.session.state.leaseMonths == 6)

        let contract = VillageDocuments.contract(strict.session.state).text
        #expect(contract.contains("每月3200元"))
        #expect(contract.contains("押金：6400元"))
        #expect(contract.contains("租期：半年"))
        #expect(contract.contains("青瓦路4号"))
    }

    // MARK: - Conversations

    @Test func wrongAnswersAreCountedAndTheQuestionComesBack() {
        var session = VillageSession()
        session.begin([
            VillageStory.quiz(
                .narrator, "“出租”是什么意思？", "What does 出租 mean?",
                VillageStory.wrong("", "for sale", VillageStory.narrate("不对。", "No.")),
                VillageStory.right("", "for rent")
            ),
            VillageStory.narrate("好。", "Good.")
        ])

        guard case .choice(let first) = session.current else {
            Issue.record("expected a question")
            return
        }
        let wrong = first.options.firstIndex { !$0.isCorrect }!
        let firstAnswer = session.choose(wrong)
        #expect(firstAnswer == .wrong)
        #expect(session.state.mistakes[1] == 1)

        guard case .line(let hint) = session.current else {
            Issue.record("expected the hint")
            return
        }
        #expect(hint.zh == "不对。")
        session.advance()

        guard case .choice(let second) = session.current else {
            Issue.record("expected the question again")
            return
        }
        #expect(second.closed == [wrong])
        let repeatedAnswer = session.choose(wrong)
        #expect(repeatedAnswer == .ignored)
        let rightAnswer = session.choose(second.options.firstIndex { $0.isCorrect }!)
        #expect(rightAnswer == .correct)

        guard case .line(let after) = session.current else {
            Issue.record("expected the story to continue")
            return
        }
        #expect(after.zh == "好。")
        #expect(session.state.stars(for: 1) == 2)
    }

    @Test func aChoiceCannotBeSkipped() {
        var session = VillageSession()
        session.begin([VillageStory.pick(.li, "好吗？", "OK?", VillageStory.option("好。", "OK."))])
        session.advance()
        guard case .choice = session.current else {
            Issue.record("the question should still be up")
            return
        }
        session.choose(0)
        #expect(!session.isBusy)
    }

    @Test func wordsAreCollectedOnceAndReportedAsNew() {
        var session = VillageSession()
        session.begin([
            VillageStory.say(.li, "房租不贵。", "The rent is not high."),
            VillageStory.say(.li, "房租和押金。", "Rent and deposit.")
        ])
        #expect(session.fresh.map(\.hanzi) == ["房租"])
        session.advance()
        #expect(session.fresh.map(\.hanzi) == ["押金"])
        #expect(session.state.learned == ["房租", "押金"])
    }

    @Test func apartmentsStayShutUntilTheAgentArrangesAViewing() {
        var session = VillageSession()
        let apartmentIsOpen = session.canPass(to: "apartmentA")
        #expect(!apartmentIsOpen)
        #expect(session.isBusy, "the player should be told why")
        while session.isBusy { session.advance() }
        let officeIsOpen = session.canPass(to: "office")
        let gardenIsOpen = session.canPass(to: "garden")
        #expect(officeIsOpen && gardenIsOpen)

        var bot = VillageBot(session: VillageSession(), preferred: .a)
        bot.play(untilQuest: 3)
        var afterAgent = bot.session
        let firstViewing = afterAgent.canPass(to: "apartmentA")
        let secondViewing = afterAgent.canPass(to: "apartmentB")
        #expect(firstViewing)
        #expect(!secondViewing)
    }

    @Test func theOtherApartmentIsLockedOnceYouHaveSigned() {
        var bot = VillageBot(session: VillageSession(), preferred: .b)
        bot.play(untilQuest: 8)
        var session = bot.session
        let homeIsOpen = session.canPass(to: "apartmentB")
        let otherIsOpen = session.canPass(to: "apartmentA")
        #expect(homeIsOpen)
        #expect(!otherIsOpen)
        #expect(!VillageStory.isPresent(slot: "lin.host", in: bot.session.state))
        #expect(VillageStory.isPresent(slot: "lin.street", in: bot.session.state))
        #expect(VillageStory.isPresent(slot: "wang.garden", in: bot.session.state))
    }

    @Test func progressSurvivesBeingSaved() throws {
        var bot = VillageBot(session: VillageSession(), preferred: .b)
        bot.play(untilQuest: 9)
        let state = bot.session.state

        let defaults = try #require(UserDefaults(suiteName: "village-tests-\(UUID().uuidString)"))
        VillageSave.store(state, in: defaults)
        #expect(VillageSave.load(from: defaults) == state)
        VillageSave.clear(in: defaults)
        #expect(VillageSave.load(from: defaults) == nil)

        var resumed = VillageBot(session: VillageSession(state: state), preferred: .b)
        let finished = resumed.play()
        #expect(finished, "\(resumed.problems)")
    }

    // MARK: - Maps

    @Test func everyMapLoadsWithItsArt() {
        for id in VillageMaps.ids {
            guard let map = VillageMaps.map(id) else {
                Issue.record("vg_map_\(id).json did not load")
                continue
            }
            #expect(map.id == id)
            var images = [map.image]
            if let home = map.home { images.append(home.image) }
            images += map.occluders.indices.map { "vg_occ_\(id)_\($0)" }
            images += map.npcs.flatMap { ["vg_npc_\($0.npc)_0", "vg_npc_\($0.npc)_1"] }
            images += (map.spots + (map.home?.spots ?? [])).compactMap(\.sprite)
            for image in images {
                #expect(UIImage(named: image) != nil, "\(id) needs \(image).png")
            }
            for spot in map.spots + (map.home?.spots ?? []) {
                if let word = spot.word {
                    #expect(VillageVocabulary.word(word) != nil, "\(id).\(spot.id) is labelled \(word)")
                }
                #expect(spot.rect != nil || (spot.sprite != nil && spot.at?.count == 2), "\(id).\(spot.id) has no position")
            }
            for zone in map.zones {
                #expect(VillageVocabulary.word(zone.word) != nil, "\(id).\(zone.id) is labelled \(zone.word)")
            }
        }
        for speaker in VillageSpeaker.allCases {
            if let portrait = speaker.portrait {
                #expect(UIImage(named: portrait) != nil, "missing \(portrait).png")
            }
        }
    }

    @Test func doorsLeadSomewhereAndBack() {
        for id in VillageMaps.ids {
            guard let map = VillageMaps.map(id) else { continue }
            for exit in map.exits {
                guard let destination = VillageMaps.map(exit.to) else {
                    Issue.record("\(id) has a door to \(exit.to), which does not exist")
                    continue
                }
                #expect(destination.spawns[exit.spawn] != nil, "\(exit.to) has no spawn \(exit.spawn)")
                #expect(destination.exits.contains { $0.to == id }, "no way back from \(exit.to) to \(id)")
            }
            for (name, spawn) in map.spawns {
                #expect(map.canStand(at: spawn.x, spawn.y, blockers: map.block), "\(id) spawn \(name) is not on the floor")
                #expect(map.exit(at: spawn.x, spawn.y) == nil, "\(id) spawn \(name) is inside a door")
            }
        }
    }

    @Test func theStoryAndTheMapsAgreeOnWhereEveryoneStands() {
        var placed: [String: String] = [:]
        for id in VillageMaps.ids {
            for person in VillageMaps.map(id)?.npcs ?? [] {
                #expect(placed[person.slot] == nil, "\(person.slot) is placed twice")
                placed[person.slot] = id
            }
        }
        #expect(placed == VillageStory.slotMaps)
    }

    /// Walks every map on a fine grid from each way in, and checks that every door, person, object and
    /// room can actually be reached on foot, with everyone who might ever stand there in the way.
    @Test(arguments: VillageMaps.ids)
    func everythingCanBeReachedOnFoot(mapID: String) throws {
        let map = try #require(VillageMaps.map(mapID))
        let step = 2.0
        let room = 3.0

        for isHome in map.home == nil ? [false] : [false, true] {
            let spots = map.spots(home: isHome)
            let blockers = map.blockers(home: isHome) + map.npcs.map { map.footprint(of: $0) } + spots.compactMap(\.footprint)
            let label = isHome ? "\(mapID) (home)" : mapID

            for (name, spawn) in map.spawns {
                var reached: Set<[Int]> = []
                var frontier = [[Int((spawn.x / step).rounded()), Int((spawn.y / step).rounded())]]
                reached.insert(frontier[0])
                while let cell = frontier.popLast() {
                    for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                        let next = [cell[0] + dx, cell[1] + dy]
                        // Every path has to be a few pixels wide, so nobody needs to thread a needle with a joystick.
                        let x = Double(next[0]) * step, y = Double(next[1]) * step
                        guard !reached.contains(next),
                              [(0.0, 0.0), (-room, 0), (room, 0), (0, -room), (0, room)].allSatisfy({
                                  map.canStand(at: x + $0.0, y + $0.1, blockers: blockers)
                              })
                        else { continue }
                        reached.insert(next)
                        frontier.append(next)
                    }
                }
                let points = reached.map { (x: Double($0[0]) * step, y: Double($0[1]) * step) }

                for exit in map.exits {
                    #expect(points.contains { exit.rect.contains($0.x, $0.y) }, "\(label): cannot walk from \(name) to the door to \(exit.to)")
                }
                for person in map.npcs {
                    #expect(points.contains { map.canTalk(to: person, from: $0.x, $0.y) }, "\(label): cannot get close to \(person.slot) from \(name)")
                }
                for spot in spots {
                    #expect(points.contains { map.canReach(spot, from: $0.x, $0.y) }, "\(label): cannot reach \(spot.id) from \(name)")
                }
                for zone in map.zones {
                    #expect(points.contains { point in zone.rects.contains { $0.contains(point.x, point.y) } }, "\(label): cannot walk into \(zone.id) from \(name)")
                }
            }
        }
    }

    @Test func questTargetsExistInTheMaps() {
        for apartment in VillageApartment.allCases {
            var bot = VillageBot(session: VillageSession(), preferred: apartment)
            for quest in 1...VillageQuests.count {
                bot.play(untilQuest: quest)
                let state = bot.session.state
                for target in VillageStory.targets(in: state) {
                    guard let map = VillageMaps.map(target.mapID) else {
                        Issue.record("quest \(quest) points at \(target), which is in no map")
                        continue
                    }
                    let isHome = VillageStory.showsHomeLayout(map: map.id, in: state)
                    switch target {
                    case .npc(let slot):
                        #expect(map.npcs.contains { $0.slot == slot })
                        #expect(VillageStory.isPresent(slot: slot, in: state), "quest \(quest) points at \(slot), who is not there")
                    case .spot(_, let id):
                        #expect(map.spots(home: isHome).contains { $0.id == id }, "quest \(quest) points at \(map.id).\(id)")
                    case .zone(_, let id):
                        #expect(map.zones.contains { $0.id == id })
                    case .anySpot:
                        #expect(map.spots(home: isHome).filter { $0.word != nil }.count >= 3)
                    }
                }
            }
        }
    }

    // MARK: - Pinyin

    @Test func vocabularyKeepsItsReadingInsideALine() {
        let tokens = VillagePinyin.tokens(for: "押金是一个月的房租。")
        #expect(tokens.first?.text == "押金")
        #expect(tokens.first?.pinyin == "yājīn")
        #expect(tokens.first?.word?.english == "deposit")
        #expect(tokens.last?.text == "房租。")
        #expect(tokens.last?.pinyin == "fángzū")
        #expect(tokens.map(\.text).joined() == "押金是一个月的房租。")
    }

    @Test func charactersWithTwoSoundsAreReadInContext() {
        #expect(VillagePinyin.reading(of: "你退租的时候，我还给你。").contains("huán gěi"))
        #expect(VillagePinyin.reading(of: "还没租到公寓？").contains("hái méi"))
        #expect(VillagePinyin.reading(of: "慢慢看，不着急！").contains("zháojí"))
        #expect(VillagePinyin.reading(of: "合同上写着租期。").contains("xiězhe"))
        #expect(VillagePinyin.reading(of: "我得联系房东。").contains("děi"))
        #expect(VillagePinyin.reading(of: "叫我王叔就行！").contains("xíng"))
        #expect(VillagePinyin.reading(of: "价格可以便宜一点儿吗？").contains("piányi"))
        #expect(VillagePinyin.reading(of: "他们了解这个小区。").contains("liǎojiě"))
    }

    @Test func stageDirectionsAreNotReadAloud() {
        #expect(VillageVoice.spokenText("（打电话）刘师傅吗？") == "刘师傅吗？")
        #expect(VillageVoice.spokenText("很好。") == "很好。")
    }
}
