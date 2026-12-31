//
//  VillageStory.swift
//  LearnChinese
//
//  Decides what happens when the player talks to someone, looks at something or walks somewhere.
//  Everything here is a pure function of the game state, so the whole story can be played without the world.
//

import Foundation

/// Somewhere the current quest wants the player to go.
nonisolated enum VillageTarget: Hashable, Sendable {
    case npc(slot: String)
    case spot(map: String, id: String)
    case zone(map: String, id: String)
    /// Any object in the map that has not been looked at yet.
    case anySpot(map: String)

    var mapID: String {
        switch self {
        case .npc(let slot): VillageStory.slotMaps[slot] ?? ""
        case .spot(let map, _), .zone(let map, _), .anySpot(let map): map
        }
    }
}

nonisolated enum VillageStory {
    /// Where each character slot stands. A character can have several slots; `isPresent` picks the live one.
    static let slotMaps: [String: String] = [
        "li.desk": "office",
        "wang.host": "apartmentA",
        "wang.visit": "apartmentA",
        "wang.garden": "garden",
        "lin.host": "apartmentB",
        "lin.visit": "apartmentB",
        "lin.street": "village",
        "zhang.garden": "garden",
        "grandpa.garden": "garden",
        "kid.street": "village",
        "chen.shop": "shop",
        "liu.street": "village",
        "liu.repairA": "apartmentA",
        "liu.repairB": "apartmentB"
    ]

    static func quest(_ state: VillageState) -> Int {
        VillageQuests.firstOpenQuest(in: state)
    }

    static func choresDone(_ state: VillageState) -> Bool {
        state.has(.q10Unpack) && state.has(.q10Clean)
    }

    private static func isVisiting(_ apartment: VillageApartment, _ state: VillageState) -> Bool {
        state.home == apartment && choresDone(state)
    }

    private static func isRepairing(_ state: VillageState) -> Bool {
        state.has(.q9Find) && !state.has(.q9Repair)
    }

    // MARK: - Who is where

    static func isPresent(slot: String, in state: VillageState) -> Bool {
        switch slot {
        case "wang.host", "lin.host": !state.hasSigned
        case "wang.garden": state.hasSigned && !isVisiting(.a, state)
        case "lin.street": state.hasSigned && !isVisiting(.b, state)
        case "wang.visit": isVisiting(.a, state)
        case "lin.visit": isVisiting(.b, state)
        case "liu.street": !isRepairing(state)
        case "liu.repairA": state.home == .a && isRepairing(state)
        case "liu.repairB": state.home == .b && isRepairing(state)
        default: slotMaps[slot] != nil
        }
    }

    static func talk(to slot: String, in state: VillageState) -> [VillageBeat] {
        switch slot {
        case "li.desk": agent(state)
        case "wang.host": wangAtHome(state)
        case "wang.garden": wangInGarden(state)
        case "wang.visit": wangVisits(state)
        case "lin.host": linAtHome(state)
        case "lin.street": linOnStreet(state)
        case "lin.visit": linVisits(state)
        case "zhang.garden": neighbor(state)
        case "grandpa.garden": grandpa(state)
        case "kid.street": kid(state)
        case "chen.shop": shopkeeper(state)
        case "liu.street": repairmanOnStreet(state)
        case "liu.repairA", "liu.repairB": repairmanAtHome(state)
        default: []
        }
    }

    // MARK: - Places

    /// True when the apartment should be drawn furnished, as the player's home.
    static func showsHomeLayout(map: String, in state: VillageState) -> Bool {
        state.furnished && state.home?.mapID == map
    }

    static func isSpotPresent(map: String, spot: String, in state: VillageState) -> Bool {
        !state.removed.contains("\(map).\(spot)")
    }

    /// Lines to play instead of going through a door, or nil when the door is open.
    static func gate(to map: String, in state: VillageState) -> [VillageBeat]? {
        guard let apartment = VillageApartment.allCases.first(where: { $0.mapID == map }) else { return nil }

        if let home = state.home {
            if home == apartment { return nil }
            return [
                narrate("门锁着。", "The door is locked."),
                me("这是\(apartment.landlord.name)的公寓。我已经租了\(home.name)。", "This is \(apartment.landlord == .wang ? "Uncle Wang" : "Ms. Lin")'s apartment. I've already rented \(home == .a ? "apartment A" : "apartment B").")
            ]
        }
        if !state.has(.q2Agent) {
            return [
                narrate("门关着，没有人开门。", "The door is closed, and nobody answers."),
                state.has(.q1Board)
                    ? me("看房要先联系中介。去中介问问吧。", "To view a place I have to contact the agent first. I'll ask at the agency.")
                    : me("我还不知道哪儿有公寓出租。先去看看布告栏吧。", "I don't know yet which apartments are for rent. I'll check the notice board first.")
            ]
        }
        if apartment == .b, !VillageQuests.isComplete(3, in: state) {
            return [
                narrate("门关着，没有人开门。", "The door is closed, and nobody answers."),
                me("小李说先看公寓A。看完再来这儿。", "Xiao Li said to view apartment A first. I'll come back here afterwards.")
            ]
        }
        return nil
    }

    /// What walking into a room does: rooms seen during a viewing tick off quest steps.
    static func zoneEffects(map: String, zone: String, in state: VillageState) -> [VillageEffect] {
        guard state.has(.q2Agent) else { return [] }
        switch (map, zone) {
        case ("apartmentA", "bedroom") where !state.has(.q3Bedroom): return [.set(.q3Bedroom)]
        case ("apartmentA", "balcony") where !state.has(.q3Balcony): return [.set(.q3Balcony)]
        case ("apartmentB", "study") where state.has(.q4Meet) && !state.has(.q4Study): return [.set(.q4Study)]
        default: return []
        }
    }

    // MARK: - Where the quest points

    static func targets(in state: VillageState) -> [VillageTarget] {
        let home = state.home?.mapID ?? ""
        let hostSlot = state.apartment == .b ? "lin.host" : "wang.host"

        switch quest(state) {
        case 1:
            return [.spot(map: "village", id: "adBoard")]
        case 2:
            return [.npc(slot: "li.desk")]
        case 3:
            guard state.has(.q3Meet) else { return [.npc(slot: "wang.host")] }
            var targets: [VillageTarget] = []
            if !state.has(.q3Bedroom) { targets.append(.zone(map: "apartmentA", id: "bedroom")) }
            if !state.has(.q3Balcony) { targets.append(.zone(map: "apartmentA", id: "balcony")) }
            if !state.has(.q3Objects) { targets.append(.anySpot(map: "apartmentA")) }
            return targets.isEmpty ? [.npc(slot: "wang.host")] : targets
        case 4:
            if !state.has(.q4Meet) { return [.npc(slot: "lin.host")] }
            if !state.has(.q4Study) { return [.zone(map: "apartmentB", id: "study")] }
            return [.npc(slot: "lin.host")]
        case 5:
            return [.npc(slot: "zhang.garden")]
        case 6:
            if state.has(.q6Decide) { return [.npc(slot: hostSlot)] }
            return [.npc(slot: "wang.host"), .npc(slot: "lin.host")]
        case 7:
            return [.npc(slot: hostSlot)]
        case 8:
            guard state.has(.q8Ask) else { return [.npc(slot: "chen.shop")] }
            let wanted: [(VillageFlag, String)] = [(.q8Sofa, "sofa"), (.q8Wardrobe, "wardrobe"), (.q8Desk, "desk"), (.q8Curtains, "curtains")]
            let missing = wanted.filter { !state.has($0.0) }.map { VillageTarget.spot(map: "shop", id: $0.1) }
            return missing.isEmpty ? [.npc(slot: "chen.shop")] : missing
        case 9:
            if !state.has(.q9Ac) { return [.spot(map: home, id: "ac")] }
            if !state.has(.q9Contact) { return [.npc(slot: state.home == .b ? "lin.street" : "wang.garden")] }
            if !state.has(.q9Find) { return [.npc(slot: "liu.street")] }
            return [.npc(slot: state.home == .b ? "liu.repairB" : "liu.repairA")]
        case 10:
            let chores = ["boxes1", "boxes2", "dust1", "dust2"]
                .filter { isSpotPresent(map: home, spot: $0, in: state) }
                .map { VillageTarget.spot(map: home, id: $0) }
            if !chores.isEmpty, !choresDone(state) { return chores }
            return [.npc(slot: state.home == .b ? "lin.visit" : "wang.visit")]
        default:
            return []
        }
    }

    // MARK: - Opening

    static func intro() -> [VillageBeat] {
        [
            narrate("你刚到这个城市，想在这里租房。", "You have just arrived in this city, and you want to rent a home here."),
            narrate("这里是青瓦路。听说这儿有公寓出租。", "This is Qingwa Road. You've heard there are apartments for rent here."),
            me("前面有一块布告栏。去看看吧。", "There's a notice board up ahead. Let's take a look.")
        ]
    }
}
