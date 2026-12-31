//
//  VillageScript.swift
//  LearnChinese
//
//  The pieces a conversation is made of: lines, word cards, choices, documents and effects.
//

import Foundation

nonisolated enum VillageSpeaker: String, Codable, Sendable, CaseIterable {
    case narrator, player, li, wang, lin, zhang, chen, liu, grandpa, kid

    var name: String {
        switch self {
        case .narrator: ""
        case .player: "你"
        case .li: "小李"
        case .wang: "王叔"
        case .lin: "林女士"
        case .zhang: "张奶奶"
        case .chen: "陈师傅"
        case .liu: "刘师傅"
        case .grandpa: "老爷爷"
        case .kid: "小朋友"
        }
    }

    var role: String {
        switch self {
        case .narrator: ""
        case .player: "You"
        case .li: "Xiao Li · rental agent"
        case .wang: "Uncle Wang · landlord"
        case .lin: "Ms. Lin · landlord"
        case .zhang: "Grandma Zhang · neighbor"
        case .chen: "Master Chen · furniture maker"
        case .liu: "Master Liu · repairman"
        case .grandpa: "Old man"
        case .kid: "Kid"
        }
    }

    var portrait: String? {
        self == .narrator ? nil : "vg_portrait_\(rawValue)"
    }
}

nonisolated enum VillageApartment: String, Codable, Sendable, CaseIterable {
    case a, b

    var mapID: String { self == .a ? "apartmentA" : "apartmentB" }
    var name: String { self == .a ? "公寓A" : "公寓B" }
    var address: String { self == .a ? "青瓦路1号" : "青瓦路4号" }
    var addressEnglish: String { self == .a ? "1 Qingwa Road" : "4 Qingwa Road" }
    var landlord: VillageSpeaker { self == .a ? .wang : .lin }
    var listedRent: Int { self == .a ? 1800 : 3200 }
    var squareMetres: Int { self == .a ? 45 : 70 }
}

nonisolated enum VillageFlag: String, Codable, Sendable, CaseIterable {
    case q1Board
    case q2Agent
    case q3Meet, q3Bedroom, q3Balcony, q3Objects, q3Furniture
    case q4Meet, q4Study, q4Compare
    case q5Neighbor
    case q6Decide, q6Negotiate
    case q7Read, q7Sign
    case q8Ask, q8Sofa, q8Wardrobe, q8Desk, q8Curtains, q8Pay
    case q9Ac, q9Contact, q9Find, q9Repair
    case q10Unpack, q10Clean, q10Landlord
}

nonisolated struct VillageLine: Sendable, Equatable {
    var speaker: VillageSpeaker
    var zh: String
    var en: String
}

nonisolated enum VillageDocument: Sendable, Equatable {
    case ads
    case rules
    case contract(signing: Bool)
}

nonisolated enum VillageEffect: Sendable, Equatable {
    case set(VillageFlag)
    case choose(VillageApartment)
    case rent(Int)
    case deposit(Int)
    case lease(months: Int)
    case inspected(String)
    case remove(String)
    case furnish
    case finish
}

nonisolated struct VillageOption: Sendable {
    var zh: String
    var en: String
    var isCorrect = true
    var then: [VillageBeat] = []
}

nonisolated struct VillageChoice: Sendable {
    enum Style: Sendable {
        /// One right answer. Wrong answers play their hint and the question comes back.
        case quiz
        /// Every option is fine; the story continues with whatever was picked.
        case pick
        /// Every option must be asked before the conversation moves on.
        case topics
    }

    var style: Style
    var prompt: VillageLine
    var options: [VillageOption]
    /// Options that can no longer be picked: wrong quiz answers already tried, topics already asked.
    var closed: Set<Int> = []
    var isShuffled = false
}

nonisolated indirect enum VillageBeat: Sendable {
    case line(VillageLine)
    case card(String)
    case choice(VillageChoice)
    case document(VillageDocument)
    case effect(VillageEffect)
}

// MARK: - Writing helpers

nonisolated extension VillageStory {
    static func say(_ speaker: VillageSpeaker, _ zh: String, _ en: String) -> VillageBeat {
        .line(VillageLine(speaker: speaker, zh: zh, en: en))
    }

    static func narrate(_ zh: String, _ en: String) -> VillageBeat {
        say(.narrator, zh, en)
    }

    static func me(_ zh: String, _ en: String) -> VillageBeat {
        say(.player, zh, en)
    }

    static func flag(_ flag: VillageFlag) -> VillageBeat {
        .effect(.set(flag))
    }

    static func card(_ hanzi: String) -> VillageBeat {
        .card(hanzi)
    }

    static func right(_ zh: String, _ en: String = "", _ then: VillageBeat...) -> VillageOption {
        VillageOption(zh: zh, en: en, isCorrect: true, then: then)
    }

    static func wrong(_ zh: String, _ en: String = "", _ then: VillageBeat...) -> VillageOption {
        VillageOption(zh: zh, en: en, isCorrect: false, then: then)
    }

    static func option(_ zh: String, _ en: String, _ then: VillageBeat...) -> VillageOption {
        VillageOption(zh: zh, en: en, isCorrect: true, then: then)
    }

    static func option(_ zh: String, _ en: String, then: [VillageBeat]) -> VillageOption {
        VillageOption(zh: zh, en: en, isCorrect: true, then: then)
    }

    static func quiz(_ speaker: VillageSpeaker = .narrator, _ zh: String, _ en: String, _ options: VillageOption...) -> VillageBeat {
        .choice(VillageChoice(style: .quiz, prompt: VillageLine(speaker: speaker, zh: zh, en: en), options: options))
    }

    static func pick(_ speaker: VillageSpeaker, _ zh: String, _ en: String, _ options: VillageOption...) -> VillageBeat {
        .choice(VillageChoice(style: .pick, prompt: VillageLine(speaker: speaker, zh: zh, en: en), options: options))
    }

    static func topics(_ speaker: VillageSpeaker, _ zh: String, _ en: String, _ options: VillageOption...) -> VillageBeat {
        .choice(VillageChoice(style: .topics, prompt: VillageLine(speaker: speaker, zh: zh, en: en), options: options))
    }
}
