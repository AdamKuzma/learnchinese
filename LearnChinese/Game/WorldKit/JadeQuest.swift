import Foundation

/// Like the bag and its farm plots, the story belongs to one play session.
struct JadeQuest: Codable {
    enum Stage: Int, Comparable, Codable {
        case li, inspect, consult, supply, mei, settle, finished
        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }
    enum Plan: String, Codable {
        case repair, new, work
        var sticks: Int { self == .repair ? 3 : self == .work ? 5 : 0 }
        var price: Int { self == .repair ? 20 : self == .new ? 60 : 0 }
    }

    static let vocabulary = ["安顿", "检查", "损坏", "修理", "家具", "材料", "预算", "质量", "节省", "收入", "种植", "院子"]
    static let people = ["李明", "周建国", "王梅"]
    static let problems = ["椅子": "chair", "桌子": "table", "墙壁": "wall", "床": "bed", "地板": "floor"]
    private(set) var stage = Stage.li
    private(set) var inspected = Set<String>()
    private(set) var notes: [String] = []
    private(set) var plan: Plan?
    private(set) var sticks = 0
    private(set) var bamboo = 0
    private(set) var furnished = false
    // Optional for older saves. Starter vegetables and shop purchases don't count.
    private var harvests: [JadeCrop: Int]?
    var giftCrop: JadeCrop? {
        JadeCrop.allCases.first { (harvests?[$0] ?? 0) > 0 }
    }
    var gardening: Bool { stage >= .settle }
    var complete: Bool { stage == .finished }
    var xp: Int { complete ? 100 : 0 }

    var nextSpeaker: String? {
        switch stage {
        case .li: return "李明"
        case .consult: return "周建国"
        case .supply:
            guard let plan, sticks >= plan.sticks else { return nil }
            return "周建国"
        case .mei: return "王梅"
        case .settle: return furnished && giftCrop != nil ? "王梅" : nil
        case .inspect, .finished: return nil
        }
    }

    var tracker: [String] {
        var steps = ["找李明了解房子的情况。"]
        guard stage > .li else { return steps }
        let total = Self.problems.count
        let count = inspected.count
        steps.append("沿村子南边的小路去小屋，检查损坏的地方（\(count)/\(total)）。")
        guard stage > .inspect else { return steps }
        steps.append("找周建国商量修理家具的办法。")
        guard let plan else { return steps }
        if plan == .new {
            steps.append("付给周建国六十枚金币，买一把新椅子。")
        } else {
            let payment = plan == .repair ? "再付二十枚金币，修好椅子。" : "用劳动换椅子。"
            steps.append("交给周建国\(plan.sticks)根木棍。" + payment)
        }
        guard stage > .supply else { return steps }
        steps.append("向王梅请教怎么种菜。")
        guard gardening else { return steps }
        steps.append("回小屋，摆好椅子。")
        guard furnished else { return steps }
        steps.append("收获蔬菜。")
        if complete || giftCrop != nil { steps.append("把收获的菜带给王梅尝尝。") }
        return steps
    }

    func questions(for name: String, after reply: String?) -> [String] {
        switch (name, stage) {
        case ("李明", .li): return ["liAsk"]
        case ("周建国", .consult):
            return reply == "zhou" ? ["repairAsk", "newAsk", "workAsk"] : ["zhouAsk"]
        case ("周建国", .supply):
            if reply == "zhou" { return ["repairAsk", "newAsk", "workAsk"] }
            var options: [String] = []
            if let plan, sticks >= plan.sticks { options.append(plan == .new ? "payAsk" : "deliverAsk") }
            if bamboo > 0 && plan != .new { options.append("bambooAsk") }
            return options + ["zhouAsk"]
        case ("王梅", .mei): return ["meiAsk"]
        case ("王梅", .settle) where nextSpeaker == name: return ["harvestAsk"]
        default: return []
        }
    }

    mutating func answer(_ question: String, npc: String, after reply: String?,
                         coins: inout Int) -> String? {
        guard questions(for: npc, after: reply).contains(question) else { return nil }
        guard let key = respond(question, coins: &coins) else { return nil }
        for note in [question, key] where !notes.contains(note) { notes.append(note) }
        return key
    }

    private mutating func respond(_ question: String, coins: inout Int) -> String? {
        switch question {
        case "liAsk": stage = .inspect; return "li"
        case "zhouAsk": return "zhou"
        case "repairAsk", "newAsk", "workAsk":
            let choice: Plan = question == "newAsk" ? .new : question == "workAsk" ? .work : .repair
            plan = choice
            stage = .supply
            return choice.rawValue
        case "bambooAsk": return "bamboo"
        case "deliverAsk", "payAsk":
            guard let plan else { return nil }
            guard sticks >= plan.sticks else { return "short" }
            guard coins >= plan.price else { return "poor" }
            coins -= plan.price
            sticks -= plan.sticks
            stage = .mei
            return "ready"
        case "meiAsk": stage = .settle; return "mei"
        case "harvestAsk":
            stage = .finished
            harvests = nil
            coins += 100
            return "gift"
        default: return nil
        }
    }

    func observation(_ name: String) -> String? {
        guard stage >= .inspect, let key = Self.problems[name], !(name == "椅子" && furnished) else { return nil }
        return key
    }

    mutating func inspect(_ name: String) -> String? {
        guard let key = observation(name) else { return nil }
        if inspected.insert(name).inserted { notes.append(key) }
        if stage == .inspect && inspected.isSuperset(of: Self.problems.keys) { stage = .consult }
        return key
    }

    mutating func collect(_ name: String) -> Bool {
        switch name {
        case "木棍": sticks += 1
        case "竹子": bamboo += 1
        default: return false
        }
        return true
    }

    mutating func furnish() {
        if stage == .settle { furnished = true }
    }

    mutating func harvested(_ crop: JadeCrop) {
        guard stage == .settle else { return }
        if harvests == nil { harvests = [:] }
        harvests?[crop, default: 0] += 1
    }

    mutating func sold(_ item: JadeItem) {
        guard let crop = JadeCrop.allCases.first(where: { $0.produce == item }),
              let count = harvests?[crop], count > 0 else { return }
        harvests?[crop] = count - 1
    }
}

extension JadeCharacter {
    var questName: String { name.components(separatedBy: "·")[0].trimmingCharacters(in: .whitespaces) }

    /// A project without the Anji cast can still play the story without adding
    /// permanent characters or altering the editor's schedules.
    static func questGuest(_ name: String) -> JadeCharacter {
        switch name {
        case "王梅":
            var mei = JadeCharacter(name: name, age: 48, occupation: "茶馆老板",
                                    appearance: JadeAppearance(hair: .knot, outfit: .apron, fabric: .cinnabar),
                                    shopEnabled: true)
            mei.offers = ([JadeItem.tea, .soap] + JadeItem.farmItems).map { item in
                var offer = item.offer
                offer.buys = JadeCrop.allCases.contains { $0.produce == item }
                offer.sells = !offer.buys
                return offer
            }
            return mei
        case "周建国":
            return JadeCharacter(name: name, age: 52, occupation: "木匠",
                                 appearance: JadeAppearance(face: .male, hair: .sweep, outfit: .vest, accessory: .moustache))
        default:
            return JadeCharacter(name: name, age: 39, occupation: "物业经理",
                                 appearance: JadeAppearance(face: .male, hair: .part, outfit: .tang, accessory: .glasses))
        }
    }
}
