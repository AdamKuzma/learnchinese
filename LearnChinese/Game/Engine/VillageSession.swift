//
//  VillageSession.swift
//  LearnChinese
//
//  Runs the story: plays conversations beat by beat, applies their effects and keeps the game state.
//  It knows nothing about SpriteKit or SwiftUI, so a whole playthrough can run in a test.
//

import Foundation

nonisolated struct VillageSession: Sendable {
    /// What is in front of the player right now.
    enum Presentation: Sendable {
        case line(VillageLine)
        case card(VillageWord)
        case choice(VillageChoice)
        case document(VillageDocument)
        case questComplete(VillageQuest)
        case ending
    }

    enum Answer: Sendable {
        case correct, wrong, picked, ignored
    }

    struct ZoneNotice: Sendable, Equatable {
        let word: VillageWord
        let isNew: Bool
    }

    private(set) var state: VillageState
    private(set) var current: Presentation?
    /// Vocabulary collected for the first time by what is on screen now.
    private(set) var fresh: [VillageWord] = []
    /// Goes up every time the presentation changes; gives the UI a stable identity for each one.
    private(set) var step = 0
    private var queue: [VillageBeat] = []

    init(state: VillageState = VillageState()) {
        self.state = state
    }

    var isBusy: Bool { current != nil }

    // MARK: - Conversations

    mutating func begin(_ beats: [VillageBeat]) {
        guard !isBusy, !beats.isEmpty else { return }
        queue = beats
        showNext()
    }

    /// Moves past a line, card, document or announcement. Choices have to be answered with `choose`.
    mutating func advance() {
        if case .choice = current { return }
        guard isBusy else { return }
        showNext()
    }

    @discardableResult
    mutating func choose(_ index: Int) -> Answer {
        guard case .choice(var choice) = current,
              choice.options.indices.contains(index),
              !choice.closed.contains(index)
        else { return .ignored }

        let option = choice.options[index]
        let collected = learn(from: option.zh)
        let answer: Answer

        switch choice.style {
        case .quiz:
            if option.isCorrect {
                queue = option.then + queue
                answer = .correct
            } else {
                state.mistakes[state.quest, default: 0] += 1
                choice.closed.insert(index)
                queue = option.then + [.choice(choice)] + queue
                answer = .wrong
            }
        case .pick:
            queue = option.then + queue
            answer = .picked
        case .topics:
            choice.closed.insert(index)
            let hasMore = choice.closed.count < choice.options.count
            queue = option.then + (hasMore ? [.choice(choice)] : []) + queue
            answer = .picked
        }

        showNext()
        fresh = collected + fresh
        return answer
    }

    private mutating func showNext() {
        fresh = []
        step += 1

        while !queue.isEmpty {
            switch queue.removeFirst() {
            case .effect(let effect):
                apply(effect)
            case .line(let line):
                fresh = learn(from: line.zh)
                current = .line(line)
                return
            case .card(let hanzi):
                guard let word = VillageVocabulary.word(hanzi) else { continue }
                fresh = learn(from: hanzi)
                current = .card(word)
                return
            case .choice(var choice):
                if choice.style == .quiz, !choice.isShuffled {
                    choice.options.shuffle()
                    choice.isShuffled = true
                }
                fresh = learn(from: choice.prompt.zh)
                current = .choice(choice)
                return
            case .document(let document):
                fresh = learn(from: VillageDocuments.paper(for: document, in: state).text)
                current = .document(document)
                return
            }
        }

        if VillageQuests.isComplete(state.quest, in: state), let quest = VillageQuests.quest(state.quest) {
            state.quest += 1
            current = .questComplete(quest)
            return
        }
        if state.finished, !state.endingSeen {
            state.endingSeen = true
            current = .ending
            return
        }
        current = nil
    }

    private mutating func apply(_ effect: VillageEffect) {
        switch effect {
        case .set(let flag):
            state.flags.insert(flag)
        case .choose(let apartment):
            state.apartment = apartment
        case .rent(let amount):
            state.rent = amount
            state.deposit = state.apartment == .b ? amount * 2 : amount
        case .deposit(let amount):
            state.deposit = amount
        case .lease(let months):
            state.leaseMonths = months
        case .inspected(let key):
            state.inspected.insert(key)
        case .remove(let key):
            state.removed.insert(key)
        case .furnish:
            state.furnished = true
        case .finish:
            state.finished = true
        }
    }

    /// Adds the vocabulary in `text` to the collection and returns the words that were new.
    @discardableResult
    private mutating func learn(from text: String) -> [VillageWord] {
        let new = VillageVocabulary.words(in: text).filter { !state.learned.contains($0.hanzi) }
        state.learned.append(contentsOf: new.map(\.hanzi))
        return new
    }

    // MARK: - The world

    mutating func startIntroIfNeeded() {
        guard !state.introSeen, !isBusy else { return }
        state.introSeen = true
        begin(VillageStory.intro())
    }

    mutating func talk(to slot: String) {
        guard VillageStory.isPresent(slot: slot, in: state) else { return }
        begin(VillageStory.talk(to: slot, in: state))
    }

    mutating func inspect(map: String, spot: String, word: String?) {
        guard VillageStory.isSpotPresent(map: map, spot: spot, in: state) else { return }
        begin(VillageStory.inspect(map: map, spot: spot, word: word, in: state))
    }

    /// Walking into a room: collects its name and ticks off any quest step it completes.
    @discardableResult
    mutating func enterZone(map: String, zone: String, word: String) -> ZoneNotice? {
        guard !isBusy else { return nil }
        for effect in VillageStory.zoneEffects(map: map, zone: zone, in: state) {
            apply(effect)
        }
        let new = learn(from: word)
        showNext()
        guard let entry = VillageVocabulary.word(word) else { return nil }
        return ZoneNotice(word: entry, isNew: new.contains(entry))
    }

    /// Checks a door. If the story keeps it shut, the reason is played and the result is false.
    mutating func canPass(to map: String) -> Bool {
        guard !isBusy else { return false }
        if let reason = VillageStory.gate(to: map, in: state) {
            begin(reason)
            return false
        }
        return true
    }

    mutating func place(map: String, x: Double, y: Double, facing: String) {
        state.mapID = map
        state.x = x
        state.y = y
        state.facing = facing
    }
}
