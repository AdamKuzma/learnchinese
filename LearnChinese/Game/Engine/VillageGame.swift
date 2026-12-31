//
//  VillageGame.swift
//  LearnChinese
//
//  Ties the story, the world and the screen together for one play session.
//

import Combine
import SwiftUI

final class VillageGame: ObservableObject {
    /// What the action button would act on right now.
    enum Nearby: Equatable {
        case talk(slot: String)
        case look(spot: String, word: String?)

        var isTalk: Bool {
            if case .talk = self { return true }
            return false
        }
    }

    struct RoomNotice: Equatable, Identifiable {
        let id: Int
        let word: VillageWord
        let isNew: Bool
    }

    @Published private(set) var session: VillageSession
    @Published private(set) var nearby: Nearby?
    @Published private(set) var roomNotice: RoomNotice?
    @Published private(set) var placeTitle: VillageMap.Title?
    /// True while a menu covers the world; the player cannot walk then.
    @Published var isPaused = false

    @Published var showsPinyin: Bool {
        didSet { UserDefaults.standard.set(showsPinyin, forKey: "village.pinyin") }
    }

    @Published var showsEnglish: Bool {
        didSet { UserDefaults.standard.set(showsEnglish, forKey: "village.english") }
    }

    @Published var speaksAloud: Bool {
        didSet {
            UserDefaults.standard.set(speaksAloud, forKey: "village.voice")
            if !speaksAloud { voice.stop() }
        }
    }

    /// Where the joystick is pushed, each axis from -1 to 1, with y pointing down the screen.
    var input = CGVector.zero

    let scene: VillageScene
    private let voice = VillageVoice()
    private var noticeCount = 0

    init() {
        let defaults = UserDefaults.standard
        showsPinyin = defaults.object(forKey: "village.pinyin") as? Bool ?? false
        showsEnglish = defaults.object(forKey: "village.english") as? Bool ?? false
        speaksAloud = defaults.object(forKey: "village.voice") as? Bool ?? true
        session = VillageSession(state: VillageSave.load() ?? VillageState())
        scene = VillageScene(size: CGSize(width: 390, height: 560))
        scene.game = self
    }

    var state: VillageState { session.state }

    /// Whether there is a game in progress to go back to.
    var hasSave: Bool { session.state.introSeen }

    // MARK: - Starting and stopping

    func start(fresh: Bool) {
        if fresh {
            VillageSave.clear()
            session = VillageSession(state: VillageState())
        }
        input = .zero
        isPaused = false
        enterSavedPlace()
        change { $0.startIntroIfNeeded() }
    }

    private func enterSavedPlace() {
        var place = (map: state.mapID, x: state.x, y: state.y, facing: state.facing)
        // A save from an older build could point somewhere that is no longer floor.
        if VillageMaps.map(place.map)?.canStand(at: place.x, place.y, blockers: []) != true {
            let fallback = VillageState()
            place = (fallback.mapID, fallback.x, fallback.y, fallback.facing)
        }
        scene.enter(mapID: place.map, x: place.x, y: place.y, facing: VillageFacing(rawValue: place.facing) ?? .down)
        placeTitle = VillageMaps.map(place.map)?.title
    }

    func leave() {
        voice.stop()
        input = .zero
        change { _ in }
    }

    // MARK: - Playing

    /// Every change to the story goes through here, so the world, the voice and the save file stay in step.
    private func change(_ body: (inout VillageSession) -> Void) {
        var next = session
        if let mapID = scene.mapID {
            next.place(map: mapID, x: scene.playerX, y: scene.playerY, facing: scene.facing.rawValue)
        }
        body(&next)
        let hasNewPresentation = next.step != session.step
        session = next

        if hasNewPresentation {
            speakCurrent()
        }
        if !session.isBusy {
            scene.refresh()
        }
        VillageSave.store(session.state)
    }

    func interact() {
        guard !session.isBusy, !isPaused, let nearby, let mapID = scene.mapID else { return }
        scene.turnPlayer(towards: nearby)
        switch nearby {
        case .talk(let slot):
            change { $0.talk(to: slot) }
        case .look(let spot, let word):
            change { $0.inspect(map: mapID, spot: spot, word: word) }
        }
    }

    func advance() {
        change { $0.advance() }
    }

    @discardableResult
    func choose(_ index: Int) -> VillageSession.Answer {
        var answer = VillageSession.Answer.ignored
        change { answer = $0.choose(index) }
        return answer
    }

    func speakCurrent() {
        guard speaksAloud else { return }
        switch session.current {
        case .line(let line):
            voice.speak(line.zh, as: line.speaker)
        case .choice(let choice):
            voice.speak(choice.prompt.zh, as: choice.prompt.speaker)
        case .card(let word):
            voice.speak(word.hanzi)
        default:
            voice.stop()
        }
    }

    func speak(_ text: String, as speaker: VillageSpeaker = .narrator) {
        voice.speak(text, as: speaker)
    }

    // MARK: - Called by the world

    func setNearby(_ value: Nearby?) {
        if nearby != value {
            nearby = value
        }
    }

    func entered(zone: VillageMap.Zone, in map: VillageMap) {
        var notice: VillageSession.ZoneNotice?
        change { notice = $0.enterZone(map: map.id, zone: zone.id, word: zone.word) }
        guard let notice else { return }

        noticeCount += 1
        let shown = RoomNotice(id: noticeCount, word: notice.word, isNew: notice.isNew)
        roomNotice = shown
        Task {
            try? await Task.sleep(for: .seconds(2.6))
            if roomNotice == shown {
                roomNotice = nil
            }
        }
    }

    func canPass(to mapID: String) -> Bool {
        var isOpen = false
        change { isOpen = $0.canPass(to: mapID) }
        return isOpen
    }

    func arrived(in map: VillageMap) {
        placeTitle = map.title
        roomNotice = nil
        change { _ in }
    }

    #if DEBUG
    /// Plays the story automatically up to a quest, for trying out later parts of the game.
    func debugSkip(toQuest quest: Int, renting apartment: VillageApartment) {
        var bot = VillageBot(session: VillageSession(state: VillageState()), preferred: apartment)
        bot.play(untilQuest: quest)
        var state = bot.session.state
        let fallback = VillageState()
        state.mapID = fallback.mapID
        state.x = fallback.x
        state.y = fallback.y
        state.introSeen = true
        session = VillageSession(state: state)
        VillageSave.store(state)
    }

    /// Lets the ending play again after the next conversation.
    func debugReplayEnding() {
        var state = session.state
        state.endingSeen = false
        session = VillageSession(state: state)
        VillageSave.store(state)
    }

    func debugPlace(map: String, x: Double, y: Double) {
        var state = session.state
        state.mapID = map
        state.x = x
        state.y = y
        state.introSeen = true
        session = VillageSession(state: state)
    }

    /// Runs `talk:<slot>` or `look:<spot>` and then taps through that many lines, answering questions correctly.
    func debugPerform(_ action: String, taps: Int) {
        let parts = action.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, let mapID = scene.mapID else { return }
        while session.isBusy {
            advance()
        }
        switch parts[0] {
        case "talk":
            change { $0.talk(to: parts[1]) }
        case "look":
            let isHome = VillageStory.showsHomeLayout(map: mapID, in: state)
            let word = VillageMaps.map(mapID)?.spots(home: isHome).first { $0.id == parts[1] }?.word
            change { $0.inspect(map: mapID, spot: parts[1], word: word) }
        default:
            return
        }
        for _ in 0..<taps {
            if case .choice(let choice) = session.current {
                let open = choice.options.indices.filter { !choice.closed.contains($0) }
                if let index = open.first(where: { choice.options[$0].isCorrect }) {
                    choose(index)
                }
            } else {
                advance()
            }
        }
    }
    #endif
}
