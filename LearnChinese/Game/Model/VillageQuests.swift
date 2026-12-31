//
//  VillageQuests.swift
//  LearnChinese
//
//  The ten quests and what finishes each of them.
//

import Foundation

nonisolated struct VillageObjective: Identifiable, Sendable {
    let flag: VillageFlag
    let zh: String
    let en: String

    var id: String { flag.rawValue }
}

nonisolated struct VillageQuest: Identifiable, Sendable {
    let number: Int
    let zh: String
    let en: String
    let summary: String
    let words: [String]
    let objectives: [VillageObjective]

    var id: Int { number }
}

nonisolated enum VillageQuests {
    static let count = 10

    static let all: [VillageQuest] = [
        VillageQuest(
            number: 1, zh: "找公寓", en: "Search for apartments",
            summary: "Read the rental notices on Qingwa Road.",
            words: ["出租", "面积", "地址", "房租"],
            objectives: [
                VillageObjective(flag: .q1Board, zh: "看布告栏上的出租广告", en: "Read the rental ads on the notice board")
            ]
        ),
        VillageQuest(
            number: 2, zh: "见中介", en: "Meet the agent",
            summary: "Tell the agent what you are looking for.",
            words: ["合适", "方便", "环境", "价格"],
            objectives: [
                VillageObjective(flag: .q2Agent, zh: "去中介，告诉小李你的要求", en: "Tell Xiao Li at the agency what you need")
            ]
        ),
        VillageQuest(
            number: 3, zh: "看公寓A", en: "View apartment A",
            summary: "Explore the rooms and look at what is in them.",
            words: ["客厅", "卧室", "阳台", "家具"],
            objectives: [
                VillageObjective(flag: .q3Meet, zh: "去公寓A见房东王叔", en: "Meet the landlord, Uncle Wang, in apartment A"),
                VillageObjective(flag: .q3Bedroom, zh: "参观卧室", en: "Look around the bedroom"),
                VillageObjective(flag: .q3Balcony, zh: "参观阳台", en: "Look around the balcony"),
                VillageObjective(flag: .q3Objects, zh: "检查三样东西", en: "Check three things in the apartment"),
                VillageObjective(flag: .q3Furniture, zh: "问王叔家具的事", en: "Ask Uncle Wang about the furniture")
            ]
        ),
        VillageQuest(
            number: 4, zh: "看公寓B", en: "View apartment B",
            summary: "Ask questions and compare the two apartments.",
            words: ["宽敞", "明亮", "安静", "比较"],
            objectives: [
                VillageObjective(flag: .q4Meet, zh: "去公寓B见房东林女士", en: "Meet the landlord, Ms. Lin, in apartment B"),
                VillageObjective(flag: .q4Study, zh: "参观书房", en: "Look around the study"),
                VillageObjective(flag: .q4Compare, zh: "和林女士比较两套公寓", en: "Compare the two apartments with Ms. Lin")
            ]
        ),
        VillageQuest(
            number: 5, zh: "见邻居", en: "Meet the neighbor",
            summary: "Learn about the neighborhood.",
            words: ["周围", "交通", "安全", "小区"],
            objectives: [
                VillageObjective(flag: .q5Neighbor, zh: "去社区花园问问张奶奶", en: "Ask Grandma Zhang in the community garden")
            ]
        ),
        VillageQuest(
            number: 6, zh: "商量", en: "Negotiate",
            summary: "Choose an apartment and talk about rent and costs.",
            words: ["商量", "押金", "费用", "水电费"],
            objectives: [
                VillageObjective(flag: .q6Decide, zh: "决定租哪一套，去找那位房东", en: "Decide which apartment to rent and go to its landlord"),
                VillageObjective(flag: .q6Negotiate, zh: "商量房租、押金和水电费", en: "Discuss the rent, the deposit and the bills")
            ]
        ),
        VillageQuest(
            number: 7, zh: "签合同", en: "Sign the contract",
            summary: "Read the rental conditions, then sign.",
            words: ["合同", "签字", "租期", "负责"],
            objectives: [
                VillageObjective(flag: .q7Read, zh: "找房东看合同", en: "Read the contract with your landlord"),
                VillageObjective(flag: .q7Sign, zh: "签字，拿钥匙", en: "Sign and get the key")
            ]
        ),
        VillageQuest(
            number: 8, zh: "买家具", en: "Furnish your apartment",
            summary: "Shop for the furniture your home is missing.",
            words: ["沙发", "衣柜", "书桌", "窗帘"],
            objectives: [
                VillageObjective(flag: .q8Ask, zh: "去家具店找陈师傅", en: "Talk to Master Chen in the furniture shop"),
                VillageObjective(flag: .q8Sofa, zh: "选一张沙发", en: "Choose a sofa"),
                VillageObjective(flag: .q8Wardrobe, zh: "选一个衣柜", en: "Choose a wardrobe"),
                VillageObjective(flag: .q8Desk, zh: "选一张书桌", en: "Choose a desk"),
                VillageObjective(flag: .q8Curtains, zh: "选窗帘", en: "Choose curtains"),
                VillageObjective(flag: .q8Pay, zh: "找陈师傅付款", en: "Pay Master Chen")
            ]
        ),
        VillageQuest(
            number: 9, zh: "修空调", en: "Fix a problem",
            summary: "Something at home is broken. Report it.",
            words: ["空调", "维修", "联系", "检查"],
            objectives: [
                VillageObjective(flag: .q9Ac, zh: "回家，开空调", en: "Go home and turn on the air conditioner"),
                VillageObjective(flag: .q9Contact, zh: "联系房东", en: "Contact your landlord"),
                VillageObjective(flag: .q9Find, zh: "请刘师傅来维修", en: "Get Master Liu to come and repair it"),
                VillageObjective(flag: .q9Repair, zh: "回家看刘师傅检查空调", en: "Go home while Master Liu checks the air conditioner")
            ]
        ),
        VillageQuest(
            number: 10, zh: "入住", en: "Move in",
            summary: "Make the new place your home.",
            words: ["搬家", "入住", "打扫", "满意"],
            objectives: [
                VillageObjective(flag: .q10Unpack, zh: "打开两个搬家的箱子", en: "Unpack the two moving boxes"),
                VillageObjective(flag: .q10Clean, zh: "打扫两处灰尘", en: "Sweep up the two dusty spots"),
                VillageObjective(flag: .q10Landlord, zh: "和来看你的房东说话", en: "Talk to your landlord, who has come to visit")
            ]
        )
    ]

    static func quest(_ number: Int) -> VillageQuest? {
        all.first { $0.number == number }
    }

    static func isComplete(_ number: Int, in state: VillageState) -> Bool {
        guard let quest = quest(number) else { return false }
        return quest.objectives.allSatisfy { state.has($0.flag) }
    }

    /// The first quest with something left to do; `count + 1` when none is.
    static func firstOpenQuest(in state: VillageState) -> Int {
        all.first { !isComplete($0.number, in: state) }?.number ?? count + 1
    }

    /// How far along a counted objective is, e.g. two of three objects checked.
    static func progress(for flag: VillageFlag, in state: VillageState) -> (done: Int, total: Int)? {
        switch flag {
        case .q3Objects:
            (min(3, state.inspectedCount(in: "apartmentA")), 3)
        case .q10Unpack:
            (min(2, state.removedCount(matching: "boxes")), 2)
        case .q10Clean:
            (min(2, state.removedCount(matching: "dust")), 2)
        default:
            nil
        }
    }
}
