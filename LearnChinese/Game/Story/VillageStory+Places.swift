//
//  VillageStory+Places.swift
//  LearnChinese
//
//  What happens when the player looks at things: the notice board, objects in the apartments, boxes and dust at home.
//

import Foundation

nonisolated extension VillageStory {
    static func inspect(map: String, spot: String, word: String?, in state: VillageState) -> [VillageBeat] {
        let key = "\(map).\(spot)"

        switch (map, spot) {
        case ("village", "adBoard"):
            return noticeBoard(state)
        case ("shop", _):
            return shopSpot(spot, in: state)
        case ("apartmentB", "rules"):
            var beats: [VillageBeat] = [
                narrate("墙上贴着《房客规定》。", "The Tenant Rules are posted on the wall."),
                .document(.rules)
            ]
            if !state.hasSigned {
                beats.append(say(.lin, "规定很重要。请记住。", "Rules matter. Please remember them."))
            }
            return beats + [.effect(.inspected(key))]
        default:
            break
        }

        if state.home?.mapID == map {
            return homeSpot(spot, word: word, key: key, state)
        }
        return viewingSpot(map: map, spot: spot, word: word, key: key, state)
    }

    // MARK: - Quest 1

    private static func noticeBoard(_ state: VillageState) -> [VillageBeat] {
        guard !state.has(.q1Board) else {
            return [.document(.ads)]
        }
        return [
            narrate("布告栏上贴着几张广告。", "A few notices are pinned to the board."),
            .document(.ads),
            quiz(
                .narrator, "“出租”是什么意思？", "What does 出租 mean?",
                wrong("", "for sale", narrate("不对。再看看广告：公寓出租，每个月要付房租。", "Not quite. Look at the ads again: the apartments are 出租, and you pay rent every month.")),
                right("", "for rent"),
                wrong("", "sold out", narrate("不对。再看看广告：公寓出租，每个月要付房租。", "Not quite. Look at the ads again: the apartments are 出租, and you pay rent every month."))
            ),
            quiz(
                .narrator, "哪一套公寓的面积更大？", "Which apartment has the larger area?",
                wrong("公寓A", "Apartment A", narrate("不对。公寓A的面积是45平方米，公寓B是70平方米。", "Not quite. Apartment A's area is 45 square metres; apartment B's is 70.")),
                right("公寓B", "Apartment B")
            ),
            quiz(
                .narrator, "公寓A的房租是多少？", "How much is the rent for apartment A?",
                right("每月1800元", "1,800 yuan a month"),
                wrong("每月3200元", "3,200 yuan a month", narrate("不对。3200元是公寓B的房租。", "Not quite. 3,200 yuan is the rent for apartment B.")),
                wrong("每月45元", "45 yuan a month", narrate("不对。45是公寓A的面积：45平方米。", "Not quite. 45 is apartment A's area: 45 square metres."))
            ),
            me("两套公寓的地址都在青瓦路。广告上说，看房要先联系中介。", "Both apartments have addresses on Qingwa Road. The ads say to contact the agency before viewing."),
            me("中介就在这条路上。去问问吧。", "The agency is right here on this road. Let's go and ask."),
            flag(.q1Board)
        ]
    }

    // MARK: - Looking around during a viewing

    private static func viewingSpot(map: String, spot: String, word: String?, key: String, _ state: VillageState) -> [VillageBeat] {
        var beats: [VillageBeat] = []
        if let word { beats.append(card(word)) }

        let landlordIsHere = !state.hasSigned
        if map == "apartmentA", landlordIsHere, let remark = wangRemarks[spot] {
            beats.append(say(.wang, remark.zh, remark.en))
        } else if map == "apartmentB", landlordIsHere, let remark = linRemarks[spot] {
            beats.append(say(.lin, remark.zh, remark.en))
        }

        beats.append(.effect(.inspected(key)))
        let alreadyCounted = state.inspected.contains(key)
        if map == "apartmentA", !state.has(.q3Objects), state.inspectedCount(in: map) + (alreadyCounted ? 0 : 1) >= 3 {
            beats.append(flag(.q3Objects))
        }
        return beats
    }

    private static let wangRemarks: [String: (zh: String, en: String)] = [
        "fridge": ("冰箱有点儿旧，不过还能用。里面……你别打开！", "The fridge is a bit old, but it still works. Inside... don't open it!"),
        "microwave": ("微波炉是去年买的，很新！", "The microwave was bought last year. Very new!"),
        "ac": ("空调……应该没问题吧。夏天开了就知道了。", "The air conditioner... should be fine, I think. We'll find out when summer comes."),
        "tv": ("电视有点儿小，可是看新闻没问题。", "The TV is a bit small, but it's fine for watching the news."),
        "table": ("这张餐桌是我爷爷的。很老，也很结实！", "This dining table was my grandfather's. Very old, and very sturdy!"),
        "chair": ("椅子只有一把。一个人住，够了吧？", "There's only one chair. For one person living alone, that's enough, right?"),
        "bed": ("这张床很舒服。我在上面睡了十年午觉！", "This bed is very comfortable. I napped on it for ten years!"),
        "washer": ("洗衣机声音有点儿大，可是洗得很干净。", "The washing machine is a bit loud, but it washes very clean."),
        "heater": ("热水器要等十分钟才有热水。你可以先唱一首歌。", "The water heater takes ten minutes to give hot water. You could sing a song while you wait."),
        "newspapers": ("啊，那是我的旧报纸。我搬走，我马上搬走！", "Ah, those are my old newspapers. I'll move them, I'll move them right away!")
    ]

    private static let linRemarks: [String: (zh: String, en: String)] = [
        "fridge": ("冰箱是新的。请保持干净。", "The fridge is new. Please keep it clean."),
        "microwave": ("微波炉用完以后，请擦干净。", "After using the microwave, please wipe it clean."),
        "ac": ("空调每年检查一次。不会有问题。", "The air conditioner is checked once a year. There will be no problems."),
        "tv": ("电视很大。晚上十点以后，请小声一点儿。", "The TV is large. After ten at night, please keep the volume down."),
        "table": ("这张餐桌可以坐六个人。", "This dining table seats six."),
        "chair": ("搬椅子的时候，请轻一点儿。", "When you move the chairs, please do it gently."),
        "bed": ("床是新换的。", "The bed has just been replaced."),
        "washer": ("洗衣机在卫生间里。晚上请不要洗衣服。", "The washing machine is in the bathroom. Please don't do laundry at night."),
        "heater": ("热水器二十四小时都有热水。", "The water heater gives hot water twenty-four hours a day.")
    ]

    // MARK: - At home

    private static func homeSpot(_ spot: String, word: String?, key: String, _ state: VillageState) -> [VillageBeat] {
        if spot.hasPrefix("boxes") { return chore(key, kind: "boxes", state) }
        if spot.hasPrefix("dust") { return chore(key, kind: "dust", state) }

        if spot == "ac", state.furnished, !state.has(.q9Repair) {
            guard !state.has(.q9Ac) else {
                return [narrate("空调还是坏的。", "The air conditioner is still broken.")]
            }
            return [
                narrate("今天很热。你想打开空调……", "It's hot today. You go to turn on the air conditioner..."),
                narrate("……没有反应。空调坏了！", "...Nothing happens. The air conditioner is broken!"),
                me("合同上写着：东西坏了，房东负责维修。我得联系房东。", "The contract says: when something breaks, the landlord is responsible for repairs. I have to contact my landlord."),
                state.home == .b
                    ? me("林女士说过，她就住在青瓦路上。", "Ms. Lin said she lives right on Qingwa Road.")
                    : me("王叔说过，有事就去社区花园找他。", "Uncle Wang said to find him in the community garden if I need anything."),
                flag(.q9Ac)
            ]
        }

        var beats: [VillageBeat] = []
        if let word { beats.append(card(word)) }
        switch spot {
        case "sofa":
            beats.append(narrate("新沙发又大又软。坐一下……太舒服了！", "The new sofa is big and soft. You sit down for a moment... so comfortable!"))
        case "desk":
            beats.append(narrate("新书桌。以后可以在这儿学中文。", "The new desk. From now on, you can study Chinese here."))
        case "wardrobe":
            beats.append(narrate("新衣柜。衣服都放进去了。", "The new wardrobe. All your clothes are inside."))
        case "curtains":
            beats.append(narrate("蓝色的新窗帘。早上不会太亮了。", "The new blue curtains. Mornings won't be too bright any more."))
        case "ac":
            beats.append(narrate("空调修好了，很凉快。", "The air conditioner is fixed. Nice and cool."))
        case "rules":
            return [narrate("墙上贴着《房客规定》。", "The Tenant Rules are posted on the wall."), .document(.rules)]
        default:
            break
        }
        return beats + [.effect(.inspected(key))]
    }

    private static func chore(_ key: String, kind: String, _ state: VillageState) -> [VillageBeat] {
        guard quest(state) >= VillageQuests.count else {
            return kind == "boxes"
                ? [narrate("搬家的箱子。空调修好以后再打开吧。", "Moving boxes. Better to unpack them once the air conditioner is fixed.")]
                : [narrate("地上有很多灰尘。空调修好以后再打扫吧。", "The floor is very dusty here. Better to clean up once the air conditioner is fixed.")]
        }

        var beats: [VillageBeat] = kind == "boxes"
            ? [narrate("你打开搬家的箱子，把东西一件一件放好。", "You open the moving box and put everything away, one thing at a time.")]
            : [narrate("这里有很多灰尘。你打扫了一下……干净了！", "It's very dusty here. You sweep it up... all clean!")]
        beats.append(.effect(.remove(key)))

        let isLast = state.removedCount(matching: kind) + 1 >= 2
        if isLast {
            let finished: VillageFlag = kind == "boxes" ? .q10Unpack : .q10Clean
            let other: VillageFlag = kind == "boxes" ? .q10Clean : .q10Unpack
            beats.append(flag(finished))
            if state.has(other) {
                beats.append(narrate("咚咚咚。有人敲门。是房东！", "Knock, knock, knock. Someone is at the door. It's your landlord!"))
            }
        }
        return beats
    }
}
