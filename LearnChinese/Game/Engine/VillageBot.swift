//
//  VillageBot.swift
//  LearnChinese
//
//  Plays the story without the world: goes wherever the quest points, talks, looks, and answers every question.
//  Tests use it to prove the game can be finished; debug builds use it to jump ahead.
//

#if DEBUG
import Foundation

nonisolated struct VillageBot {
    var session: VillageSession
    /// The apartment the bot rents when the story lets it choose.
    var preferred: VillageApartment
    /// Which answer to give when every option is acceptable: the first, or the last.
    var picksLast = false
    /// A line for every problem the bot ran into; empty after a clean run.
    private(set) var problems: [String] = []
    /// Every piece of Chinese the bot was shown, in order.
    private(set) var transcript: [String] = []

    init(session: VillageSession, preferred: VillageApartment, picksLast: Bool = false) {
        self.session = session
        self.preferred = preferred
        self.picksLast = picksLast
    }

    /// Plays until the given quest is the current one. Pass `VillageQuests.count + 1` to finish the game.
    @discardableResult
    mutating func play(untilQuest goal: Int = VillageQuests.count + 1) -> Bool {
        session.startIntroIfNeeded()
        finishConversation()

        var turns = 0
        while session.state.quest < goal {
            turns += 1
            guard turns < 400 else {
                problems.append("gave up at quest \(session.state.quest)")
                return false
            }
            guard takeTurn() else { return false }
        }
        return true
    }

    private mutating func takeTurn() -> Bool {
        let state = session.state
        let targets = VillageStory.targets(in: state)
        let wantedSlot = preferred == .a ? "wang.host" : "lin.host"
        guard let target = targets.first(where: { $0 == .npc(slot: wantedSlot) }) ?? targets.first else {
            problems.append("quest \(state.quest) points nowhere")
            return false
        }
        guard travel(to: target.mapID), let map = VillageMaps.map(target.mapID) else { return false }

        let isHome = VillageStory.showsHomeLayout(map: map.id, in: session.state)
        let spots = map.spots(home: isHome).filter { VillageStory.isSpotPresent(map: map.id, spot: $0.id, in: session.state) }
        let before = session.state

        switch target {
        case .npc(let slot):
            guard map.npcs.contains(where: { $0.slot == slot }), VillageStory.isPresent(slot: slot, in: session.state) else {
                problems.append("\(slot) is not in \(map.id)")
                return false
            }
            session.talk(to: slot)
        case .spot(_, let id):
            guard let spot = spots.first(where: { $0.id == id }) else {
                problems.append("\(map.id) has no spot \(id)")
                return false
            }
            session.inspect(map: map.id, spot: spot.id, word: spot.word)
        case .anySpot:
            guard let spot = spots.first(where: { $0.word != nil && !session.state.inspected.contains("\(map.id).\($0.id)") }) else {
                problems.append("\(map.id) has nothing left to look at")
                return false
            }
            session.inspect(map: map.id, spot: spot.id, word: spot.word)
        case .zone(_, let id):
            guard let zone = map.zones.first(where: { $0.id == id }) else {
                problems.append("\(map.id) has no room \(id)")
                return false
            }
            session.enterZone(map: map.id, zone: zone.id, word: zone.word)
        }
        finishConversation()

        if session.state == before {
            problems.append("nothing happened at \(target) during quest \(before.quest)")
            return false
        }
        return true
    }

    /// Walks through doors the way the player would: indoors, the only way anywhere is back to the street.
    private mutating func travel(to mapID: String) -> Bool {
        var hops = 0
        while session.state.mapID != mapID {
            hops += 1
            guard hops <= 2, let here = VillageMaps.map(session.state.mapID) else {
                problems.append("cannot get from \(session.state.mapID) to \(mapID)")
                return false
            }
            guard let door = here.exits.first(where: { $0.to == mapID }) ?? here.exits.first(where: { $0.to == "village" }),
                  let spawn = VillageMaps.map(door.to)?.spawns[door.spawn]
            else {
                problems.append("\(here.id) has no door towards \(mapID)")
                return false
            }
            guard session.canPass(to: door.to) else {
                finishConversation()
                problems.append("the door to \(door.to) is shut during quest \(session.state.quest)")
                return false
            }
            session.place(map: door.to, x: spawn.x, y: spawn.y, facing: spawn.facing)
            // Arriving in a room announces it, exactly as it does in the world.
            if let there = VillageMaps.map(door.to), let zone = there.zone(at: spawn.x, spawn.y) {
                session.enterZone(map: there.id, zone: zone.id, word: zone.word)
                finishConversation()
            }
        }
        return true
    }

    private mutating func finishConversation() {
        var steps = 0
        while let current = session.current {
            steps += 1
            guard steps < 500 else {
                problems.append("a conversation never ended during quest \(session.state.quest)")
                return
            }
            guard case .choice(let choice) = current else {
                switch current {
                case .line(let line): transcript.append(line.zh)
                case .document(let document): transcript.append(VillageDocuments.paper(for: document, in: session.state).text)
                default: break
                }
                session.advance()
                continue
            }
            transcript.append(choice.prompt.zh)
            transcript += choice.options.map(\.zh).filter { !$0.isEmpty }
            let open = choice.options.indices.filter { !choice.closed.contains($0) }
            let index: Int?
            switch choice.style {
            case .quiz: index = open.first { choice.options[$0].isCorrect }
            case .pick:
                // Some picks have a polite way out ("I'll keep looking"); the bot never takes it.
                let moving = open.filter { changesSomething(choice.options[$0].then) }
                let candidates = moving.isEmpty ? open : moving
                index = picksLast ? candidates.last : candidates.first
            case .topics: index = open.first
            }
            guard let index else {
                problems.append("no answer left for “\(choice.prompt.zh)”")
                return
            }
            session.choose(index)
        }
    }

    private func changesSomething(_ beats: [VillageBeat]) -> Bool {
        beats.contains { beat in
            switch beat {
            case .effect: true
            case .choice(let choice): choice.options.contains { changesSomething($0.then) }
            case .line, .card, .document: false
            }
        }
    }
}
#endif
