//
//  VillageStory+Shop.swift
//  LearnChinese
//
//  Master Chen and his furniture shop.
//

import Foundation

nonisolated extension VillageStory {
    private static let shoppingList: [(spot: String, flag: VillageFlag)] = [
        ("sofa", .q8Sofa), ("wardrobe", .q8Wardrobe), ("desk", .q8Desk), ("curtains", .q8Curtains)
    ]

    private static func hasChosenEverything(_ state: VillageState) -> Bool {
        shoppingList.allSatisfy { state.has($0.flag) }
    }

    static func shopkeeper(_ state: VillageState) -> [VillageBeat] {
        guard state.hasSigned else {
            return [
                say(.chen, "欢迎光临！随便看看。", "Welcome! Have a look around."),
                say(.chen, "还没租到公寓？租到了再来，我给你一个好价格！", "No apartment yet? Come back when you have one, and I'll give you a good price!")
            ]
        }
        if state.has(.q8Pay) {
            return [
                say(.chen, "家具用得满意吗？", "Are you happy with the furniture?"),
                say(.chen, "有问题就来找我。我做的家具，我负责！", "If there's a problem, come to me. I made that furniture, and I stand by it!")
            ]
        }
        if !state.has(.q8Ask) { return shopWelcome(state) }
        if !hasChosenEverything(state) {
            return [say(.chen, "慢慢选。沙发、衣柜、书桌、窗帘，店里都有。看到喜欢的就告诉我！", "Take your time choosing. Sofas, wardrobes, desks, curtains: the shop has them all. Tell me when you see one you like!")]
        }
        return shopCheckout(state)
    }

    private static func shopWelcome(_ state: VillageState) -> [VillageBeat] {
        let landlord = state.apartment == .b ? "林女士" : "老王"
        let landlordEnglish = state.apartment == .b ? "Ms. Lin" : "Old Wang"
        let hint = say(.chen, "这些你的公寓里已经有了吧？再想想，房东说要买什么？", "Your apartment has those already, doesn't it? Think again: what did your landlord say to buy?")
        return [
            say(.chen, "欢迎光临！哦，你就是\(landlord)的新房客吧？", "Welcome! Oh, you must be \(landlordEnglish)'s new tenant?"),
            say(.chen, "我做了三十年家具，店里的每一件都是我自己做的。", "I've been making furniture for thirty years. Every piece in this shop is my own work."),
            quiz(
                .chen, "你的公寓缺什么家具？", "What furniture is your apartment missing?",
                wrong("冰箱、空调和电视", "A fridge, an air conditioner and a TV", hint),
                right("沙发、衣柜、书桌和窗帘", "A sofa, a wardrobe, a desk and curtains"),
                wrong("床、餐桌和椅子", "A bed, a dining table and a chair", hint)
            ),
            say(.chen, "没问题，都有！你在店里走一走，看到喜欢的就告诉我。", "No problem, I have them all! Walk around the shop, and tell me when you see something you like."),
            flag(.q8Ask)
        ]
    }

    private static func shopCheckout(_ state: VillageState) -> [VillageBeat] {
        let home = state.apartment ?? .a
        let other: VillageApartment = home == .a ? .b : .a
        let hint = say(.chen, "嗯？那不是你家吧？再想想你的地址。", "Hm? That's not your place, is it? Think about your address again.")
        return [
            say(.chen, "都选好了？沙发、衣柜、书桌、窗帘，一共一千零五十元。", "All chosen? Sofa, wardrobe, desk, curtains: that comes to 1,050 yuan."),
            quiz(
                .narrator, "你想问能不能便宜一点儿。怎么说？", "You want to ask if it could be a little cheaper. How do you say it?",
                right("陈师傅，价格可以便宜一点儿吗？", "Master Chen, could the price be a little lower?"),
                wrong("陈师傅，价格可以贵一点儿吗？", "Master Chen, could the price be a little higher?", say(.chen, "贵一点儿？哈哈，你真有意思！你想说的是“便宜”吧？", "A little higher? Haha, you're a funny one! You mean 便宜, cheaper, don't you?")),
                wrong("陈师傅，我不想付款。", "Master Chen, I don't want to pay.", say(.chen, "不付款可不行啊！你想问的是价格吧？", "Not paying won't do! You wanted to ask about the price, didn't you?"))
            ),
            say(.chen, "哈哈，新邻居嘛！一千元，不能再少了。", "Haha, well, you're a new neighbor! 1,000 yuan. I can't go any lower."),
            pick(
                .chen, "你怎么付款？", "How will you pay?",
                option("我用手机付款。", "I'll pay with my phone."),
                option("我付现金。", "I'll pay cash.")
            ),
            say(.chen, "好嘞，收到了！今天下午我把家具送到你家。", "Lovely, got it! I'll deliver the furniture to your home this afternoon."),
            quiz(
                .chen, "你的地址是哪儿？", "What's your address?",
                home == .a ? right(home.address, home.addressEnglish) : wrong(other.address, other.addressEnglish, hint),
                wrong("青瓦路14号", "14 Qingwa Road", hint),
                home == .a ? wrong(other.address, other.addressEnglish, hint) : right(home.address, home.addressEnglish)
            ),
            say(.chen, "\(home.address)，记住了！搬家辛苦了，以后常来！", "\(home.addressEnglish), got it! Moving is hard work. Come by again any time!"),
            flag(.q8Pay),
            .effect(.furnish),
            narrate("下午，新家具送到了。回家看看吧！", "In the afternoon, the new furniture arrives. Go home and take a look!")
        ]
    }

    // MARK: - Things on the shop floor

    static func shopSpot(_ spot: String, in state: VillageState) -> [VillageBeat] {
        let shopping = state.has(.q8Ask) && !state.has(.q8Pay)

        func offer(_ word: String, _ pitch: VillageBeat, flag wanted: VillageFlag, taken: VillageBeat) -> [VillageBeat] {
            guard shopping else { return [card(word), pitch] }
            if state.has(wanted) { return [card(word), taken] }
            return [
                card(word),
                pitch,
                pick(
                    .chen, "怎么样？", "What do you think?",
                    option("就要这个。", "I'll take this one.", then: [
                        flag(wanted),
                        say(.chen, "好眼光！", "You have a good eye!")
                    ]),
                    option("我再看看。", "I'll keep looking.", say(.chen, "好，慢慢看。", "Sure, take your time."))
                )
            ]
        }

        switch spot {
        case "sofa":
            return offer(
                "沙发", say(.chen, "这张沙发又大又软，坐三个人没问题。三百元。", "This sofa is big and soft. It seats three, no problem. 300 yuan."),
                flag: .q8Sofa, taken: say(.chen, "这张沙发已经是你的了。", "This sofa is already yours.")
            )
        case "wardrobe":
            return offer(
                "衣柜", say(.chen, "这个衣柜是用老木头做的，可以放很多衣服。四百元。", "This wardrobe is made of old timber and holds a lot of clothes. 400 yuan."),
                flag: .q8Wardrobe, taken: say(.chen, "这个衣柜已经是你的了。", "This wardrobe is already yours.")
            )
        case "desk":
            return offer(
                "书桌", say(.chen, "这张书桌很结实，看书、工作都合适。两百五十元。", "This desk is very sturdy, good for reading and for working. 250 yuan."),
                flag: .q8Desk, taken: say(.chen, "这张书桌已经是你的了。", "This desk is already yours.")
            )
        case "curtains":
            return offer(
                "窗帘", say(.chen, "窗帘有红色的，也有蓝色的。蓝色的挂在卧室里最好看。一百元。", "The curtains come in red and in blue. The blue ones look best in a bedroom. 100 yuan."),
                flag: .q8Curtains, taken: say(.chen, "蓝色的窗帘已经是你的了。", "The blue curtains are already yours.")
            )
        case "bed":
            return [card("床"), say(.chen, "这张床很舒服。不过，你的公寓里已经有床了吧？", "This bed is very comfortable. But your apartment already has a bed, doesn't it?")]
        case "table":
            return [card("餐桌"), say(.chen, "这张餐桌是圆的。一家人坐在一起吃饭，最好了。", "This dining table is round. Nothing better for a family eating together.")]
        case "chair":
            return [card("椅子"), say(.chen, "椅子不卖。你买书桌，我送你一把！", "The chair isn't for sale. Buy a desk, and I'll give you one for free!")]
        default:
            return []
        }
    }
}
