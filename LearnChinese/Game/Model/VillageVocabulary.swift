//
//  VillageVocabulary.swift
//  LearnChinese
//
//  The 68 words the village game teaches.
//

import Foundation

nonisolated enum VillageWordCategory: String, CaseIterable, Sendable {
    case people, rooms, furniture, appliances, property, renting, money, describing

    var zh: String {
        switch self {
        case .people: "人物"
        case .rooms: "房间"
        case .furniture: "家具"
        case .appliances: "电器"
        case .property: "房子"
        case .renting: "租房"
        case .money: "钱和合同"
        case .describing: "描述和动作"
        }
    }

    var en: String {
        switch self {
        case .people: "People"
        case .rooms: "Rooms"
        case .furniture: "Furniture"
        case .appliances: "Appliances"
        case .property: "Property"
        case .renting: "Renting"
        case .money: "Money & contracts"
        case .describing: "Descriptions & actions"
        }
    }
}

nonisolated struct VillageWord: Identifiable, Hashable, Sendable {
    let hanzi: String
    let pinyin: String
    let english: String
    let category: VillageWordCategory

    var id: String { hanzi }
}

nonisolated enum VillageVocabulary {
    static let all: [VillageWord] = {
        let table: [(VillageWordCategory, [(String, String, String)])] = [
            (.people, [
                ("房东", "fángdōng", "landlord"),
                ("房客", "fángkè", "tenant"),
                ("邻居", "línjū", "neighbor"),
                ("中介", "zhōngjiè", "agent; agency"),
                ("室友", "shìyǒu", "roommate")
            ]),
            (.rooms, [
                ("客厅", "kètīng", "living room"),
                ("卧室", "wòshì", "bedroom"),
                ("厨房", "chúfáng", "kitchen"),
                ("卫生间", "wèishēngjiān", "bathroom"),
                ("阳台", "yángtái", "balcony"),
                ("书房", "shūfáng", "study"),
                ("走廊", "zǒuláng", "hallway")
            ]),
            (.furniture, [
                ("家具", "jiājù", "furniture"),
                ("沙发", "shāfā", "sofa"),
                ("床", "chuáng", "bed"),
                ("衣柜", "yīguì", "wardrobe"),
                ("书桌", "shūzhuō", "desk"),
                ("椅子", "yǐzi", "chair"),
                ("餐桌", "cānzhuō", "dining table"),
                ("窗帘", "chuānglián", "curtains")
            ]),
            (.appliances, [
                ("冰箱", "bīngxiāng", "fridge"),
                ("空调", "kōngtiáo", "air conditioner"),
                ("洗衣机", "xǐyījī", "washing machine"),
                ("电视", "diànshì", "television"),
                ("热水器", "rèshuǐqì", "water heater"),
                ("微波炉", "wēibōlú", "microwave")
            ]),
            (.property, [
                ("小区", "xiǎoqū", "residential community"),
                ("楼层", "lóucéng", "floor; storey"),
                ("面积", "miànjī", "area; size"),
                ("地址", "dìzhǐ", "address"),
                ("环境", "huánjìng", "surroundings; environment"),
                ("周围", "zhōuwéi", "around; nearby"),
                ("交通", "jiāotōng", "transport"),
                ("电梯", "diàntī", "elevator")
            ]),
            (.renting, [
                ("租房", "zūfáng", "to rent a home"),
                ("出租", "chūzū", "for rent; to rent out"),
                ("搬家", "bānjiā", "to move house"),
                ("看房", "kànfáng", "to view a home"),
                ("联系", "liánxì", "to contact"),
                ("选择", "xuǎnzé", "to choose; choice"),
                ("参观", "cānguān", "to look around; to tour"),
                ("入住", "rùzhù", "to move in"),
                ("退租", "tuìzū", "to end a lease")
            ]),
            (.money, [
                ("房租", "fángzū", "rent"),
                ("押金", "yājīn", "deposit"),
                ("合同", "hétong", "contract"),
                ("费用", "fèiyòng", "fees; costs"),
                ("付款", "fùkuǎn", "to pay"),
                ("签字", "qiānzì", "to sign"),
                ("水电费", "shuǐdiànfèi", "water and electricity bills"),
                ("租期", "zūqī", "lease term"),
                ("价格", "jiàgé", "price")
            ]),
            (.describing, [
                ("安静", "ānjìng", "quiet"),
                ("方便", "fāngbiàn", "convenient"),
                ("干净", "gānjìng", "clean"),
                ("宽敞", "kuānchang", "spacious"),
                ("明亮", "míngliàng", "bright"),
                ("合适", "héshì", "suitable"),
                ("满意", "mǎnyì", "satisfied"),
                ("安全", "ānquán", "safe"),
                ("拥挤", "yōngjǐ", "crowded"),
                ("商量", "shāngliang", "to discuss; to negotiate"),
                ("比较", "bǐjiào", "to compare"),
                ("决定", "juédìng", "to decide; decision"),
                ("维修", "wéixiū", "to repair"),
                ("打扫", "dǎsǎo", "to clean up"),
                ("检查", "jiǎnchá", "to check; to inspect"),
                ("负责", "fùzé", "to be responsible for")
            ])
        ]
        return table.flatMap { category, words in
            words.map { VillageWord(hanzi: $0.0, pinyin: $0.1, english: $0.2, category: category) }
        }
    }()

    private static let byHanzi: [String: VillageWord] = Dictionary(uniqueKeysWithValues: all.map { ($0.hanzi, $0) })
    private static let longest = all.map(\.hanzi.count).max() ?? 1

    static func word(_ hanzi: String) -> VillageWord? {
        byHanzi[hanzi]
    }

    static func words(in category: VillageWordCategory) -> [VillageWord] {
        all.filter { $0.category == category }
    }

    /// The vocabulary word that starts at `index`, preferring the longest one (水电费 over nothing, 卫生间 over nothing).
    static func word(in characters: [Character], at index: Int) -> VillageWord? {
        var length = min(longest, characters.count - index)
        while length > 0 {
            if let word = byHanzi[String(characters[index..<index + length])] {
                return word
            }
            length -= 1
        }
        return nil
    }

    /// Vocabulary words in the order they appear in `text`, without repeats.
    static func words(in text: String) -> [VillageWord] {
        let characters = Array(text)
        var found: [VillageWord] = []
        var index = 0
        while index < characters.count {
            if let word = word(in: characters, at: index) {
                if !found.contains(word) {
                    found.append(word)
                }
                index += word.hanzi.count
            } else {
                index += 1
            }
        }
        return found
    }
}
