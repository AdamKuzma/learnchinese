//
//  VillageStory+Wang.swift
//  LearnChinese
//
//  Uncle Wang, landlord of apartment A: warm, generous, and always looking for something he just put down.
//

import Foundation

nonisolated extension VillageStory {
    // MARK: - In apartment A, before the contract is signed

    static func wangAtHome(_ state: VillageState) -> [VillageBeat] {
        switch quest(state) {
        case ...3:
            if !state.has(.q3Meet) { return wangWelcome() }
            if state.has(.q3Bedroom), state.has(.q3Balcony), state.has(.q3Objects) { return wangFurniture() }
            var beats = [say(.wang, "慢慢看，不着急！", "Take your time, no rush!")]
            if !state.has(.q3Bedroom) || !state.has(.q3Balcony) {
                beats.append(say(.wang, "卧室和阳台都在右边，你去参观一下。", "The bedroom and the balcony are both on the right. Go and have a look around."))
            }
            if !state.has(.q3Objects) {
                beats.append(say(.wang, "冰箱、电视、洗衣机……你随便检查！", "The fridge, the TV, the washing machine... check whatever you like!"))
            }
            return beats
        case 4, 5:
            return [
                say(.wang, "回来啦？慢慢想，不着急。", "Back again? Think it over, no rush."),
                say(.wang, "我在找我的钥匙……你看见了吗？", "I'm looking for my keys... have you seen them?")
            ]
        case 6:
            if state.apartment == .b {
                return [say(.wang, "听说你选择了林女士的公寓？没关系，没关系！以后我们还是邻居嘛！", "I hear you chose Ms. Lin's apartment? No problem, no problem! We'll still be neighbors!")]
            }
            return state.has(.q6Decide) ? wangNegotiation() : wangDecision()
        default:
            if state.apartment == .b {
                return [say(.wang, "林女士的合同很长吧？哈哈，慢慢看！", "Ms. Lin's contract is long, isn't it? Haha, take your time reading it!")]
            }
            return wangContract(state)
        }
    }

    private static func wangWelcome() -> [VillageBeat] {
        let hint = say(.wang, "哈哈，不是不是。这里有餐桌，有电视，是客厅。", "Haha, no, no. There's a dining table and a TV here. It's the living room.")
        return [
            say(.wang, "哎呀，你来啦！小李给我打电话了。欢迎欢迎！", "Ah, you're here! Xiao Li phoned me. Welcome, welcome!"),
            say(.wang, "不好意思，家里有点儿乱……我的眼镜呢？啊，在头上。", "Sorry, the place is a bit of a mess... Where are my glasses? Ah. On my head."),
            say(.wang, "我姓王，是这套公寓的房东。叫我王叔就行！", "My surname is Wang, and I'm the landlord of this apartment. Just call me Uncle Wang!"),
            say(.wang, "这里是客厅。吃饭、看电视，都在这儿。", "This is the living room. Eating, watching TV: it all happens here."),
            quiz(
                .wang, "考考你：我们现在在哪个房间？", "Pop quiz: which room are we in right now?",
                wrong("卧室", "The bedroom", hint),
                right("客厅", "The living room"),
                wrong("厨房", "The kitchen", hint)
            ),
            say(.wang, "对啦！卧室和阳台在右边，厨房和卫生间在左边。你随便参观！", "That's it! The bedroom and the balcony are on the right; the kitchen and the bathroom are on the left. Look around as much as you like!"),
            say(.wang, "东西也可以随便检查。冰箱、空调、洗衣机，都看看！", "Feel free to check things, too. The fridge, the air conditioner, the washing machine: have a look at everything!"),
            say(.wang, "看完了再来找我，我们聊聊家具的事。", "Come back to me when you're done, and we'll talk about the furniture."),
            flag(.q3Meet)
        ]
    }

    private static func wangFurniture() -> [VillageBeat] {
        [
            pick(
                .wang, "都看完了？怎么样？", "Seen everything? What do you think?",
                option("很不错！", "Very nice!", say(.wang, "哈哈，我也觉得不错！", "Haha, I think so too!")),
                option("有点儿乱……", "It's a bit messy...", say(.wang, "哈哈哈，对不起！我明天打扫，一定打扫！", "Hahaha, sorry! I'll clean up tomorrow. I promise!"))
            ),
            quiz(
                .narrator, "你想问家具的事。怎么问？", "You want to ask about the furniture. How do you ask?",
                wrong("这套公寓有几位房东？", "How many landlords does this apartment have?", narrate("不对。你想问的是家具。", "Not quite. You want to ask about the furniture.")),
                wrong("这套公寓在哪个小区？", "Which community is this apartment in?", narrate("不对。你想问的是家具。", "Not quite. You want to ask about the furniture.")),
                right("这套公寓有哪些家具？", "What furniture does this apartment have?")
            ),
            say(.wang, "家具嘛……有床，有餐桌，还有一把椅子。", "Furniture, hmm... There's a bed, a dining table, and one chair."),
            say(.wang, "没有沙发，没有衣柜，也没有书桌。上一位房客搬家的时候都带走了。", "No sofa, no wardrobe, and no desk. The last tenant took them all when he moved out."),
            say(.wang, "窗帘……哎，窗帘我也找不到了。", "The curtains... ah, I can't find the curtains either."),
            quiz(
                .narrator, "公寓A没有什么家具？", "Which furniture is missing from apartment A?",
                right("沙发、衣柜和书桌", "A sofa, a wardrobe and a desk"),
                wrong("床和餐桌", "A bed and a dining table", say(.wang, "床和餐桌都有啊！没有的是沙发、衣柜和书桌。", "There is a bed and a dining table! What's missing is a sofa, a wardrobe and a desk.")),
                wrong("冰箱和电视", "A fridge and a TV", say(.wang, "冰箱和电视都有啊！没有的是沙发、衣柜和书桌。", "There is a fridge and a TV! What's missing is a sofa, a wardrobe and a desk."))
            ),
            say(.wang, "不过房租便宜嘛！家具店就在旁边，陈师傅的东西又好又不贵。", "But the rent is cheap! The furniture shop is right next door, and Master Chen's things are good and not expensive."),
            say(.wang, "你再去看看公寓B，比较一下。林女士的公寓很漂亮，就是……有点儿贵。", "Go and see apartment B as well, and compare. Ms. Lin's apartment is beautiful. It's just... a little expensive."),
            flag(.q3Furniture)
        ]
    }

    // MARK: - Quest 6

    private static func wangDecision() -> [VillageBeat] {
        [
            pick(
                .wang, "回来啦！想好了吗？", "You're back! Have you made up your mind?",
                option("我想租这套公寓。", "I'd like to rent this apartment.", then: [
                    .effect(.choose(.a)),
                    .effect(.rent(VillageApartment.a.listedRent)),
                    flag(.q6Decide),
                    say(.wang, "太好了！我就知道你会喜欢这儿！你的选择没有错！", "Wonderful! I knew you'd like it here! You've made the right choice!")
                ] + wangNegotiation()),
                option("我还要再想想。", "I need to think about it some more.", say(.wang, "好好好，不着急。想好了再来！", "Fine, fine, no rush. Come back when you've decided!"))
            )
        ]
    }

    private static func wangNegotiation() -> [VillageBeat] {
        [
            quiz(
                .narrator, "你想问房租能不能便宜一点儿。怎么说最有礼貌？", "You want to ask if the rent could be a little lower. What is the most polite way to say it?",
                wrong("房租太贵了，我不付！", "The rent is too high. I won't pay it!", say(.wang, "哎……你这么说，王叔很难过。", "Oh... it makes Uncle Wang sad when you put it like that.")),
                right("王叔，房租可以商量吗？", "Uncle Wang, is the rent open to discussion?"),
                wrong("王叔，你的公寓太乱了。", "Uncle Wang, your apartment is too messy.", say(.wang, "哎……你这么说，王叔很难过。", "Oh... it makes Uncle Wang sad when you put it like that."))
            ),
            say(.wang, "商量？可以，可以！广告上写的是1800元……", "Discuss it? Sure, sure! The ad said 1,800 yuan..."),
            pick(
                .wang, "那就每月1700元吧！怎么样？", "Let's say 1,700 yuan a month, then! How's that?",
                option("谢谢王叔！1700元可以。", "Thank you, Uncle Wang! 1,700 yuan is fine.", then: [
                    .effect(.rent(1700)),
                    say(.wang, "好，就这么决定了！", "Good, that's decided, then!")
                ]),
                option("1600元可以吗？我想住很久。", "Could it be 1,600 yuan? I'd like to stay a long time.", then: [
                    .effect(.rent(1600)),
                    say(.wang, "1600……哎呀……好吧好吧！你是个好房客，就1600元！", "1,600... oh dear... all right, all right! You're a good tenant. 1,600 it is!")
                ])
            ),
            say(.wang, "押金是一个月的房租。你退租的时候，我还给你。", "The deposit is one month's rent. When you end the lease, I give it back to you."),
            quiz(
                .narrator, "你想知道水和电的钱谁付。应该问什么？", "You want to know who pays for water and electricity. What should you ask?",
                right("水电费怎么算？", "How do the water and electricity bills work?"),
                wrong("押金怎么算？", "How does the deposit work?", narrate("押金已经说过了。水和电的钱叫“水电费”。", "The deposit has been covered already. The money for water and electricity is called 水电费.")),
                wrong("面积怎么算？", "How is the area worked out?", narrate("面积是公寓的大小。水和电的钱叫“水电费”。", "面积 is the size of the apartment. The money for water and electricity is called 水电费."))
            ),
            say(.wang, "水电费你自己付，每个月大概两百元。没有别的费用了！", "You pay the water and electricity yourself, about 200 yuan a month. There are no other fees!"),
            quiz(
                .wang, "哎，我刚才说了什么？你帮我记一下：押金是多少？", "Um, what did I just say? Help me remember: how much is the deposit?",
                wrong("两个月的房租", "Two months' rent", say(.wang, "不对不对……是一个月的。我自己都差点儿忘了，哈哈！", "No, no... it's one month's. I nearly forgot myself, haha!")),
                wrong("不用押金", "There is no deposit", say(.wang, "不对不对……是一个月的。我自己都差点儿忘了，哈哈！", "No, no... it's one month's. I nearly forgot myself, haha!")),
                right("一个月的房租", "One month's rent")
            ),
            .effect(.lease(months: 12)),
            say(.wang, "对对对！好，我去找合同……合同放在哪儿了呢？", "Yes, yes, yes! Right, I'll go and get the contract... now where did I put the contract?"),
            say(.wang, "你等一下再来找我签字！", "Come back to me in a moment to sign!"),
            flag(.q6Negotiate)
        ]
    }

    // MARK: - Quest 7

    private static func wangContract(_ state: VillageState) -> [VillageBeat] {
        [
            say(.wang, "合同找到了！在冰箱上面……别问我为什么。", "Found the contract! It was on top of the fridge... don't ask me why."),
            say(.wang, "你先看看。没问题的话，我们就签字。", "Have a read first. If everything's fine, we'll sign."),
            .document(.contract(signing: false)),
            flag(.q7Read),
            quiz(
                .narrator, "合同上的租期是多久？", "How long is the lease term in the contract?",
                wrong("一个月", "One month", narrate("再看看合同：“租期：一年”。", "Look at the contract again: 租期：一年.")),
                right("一年", "One year"),
                wrong("十年", "Ten years", narrate("再看看合同：“租期：一年”。", "Look at the contract again: 租期：一年."))
            ),
            quiz(
                .narrator, "空调、热水器坏了，谁负责维修？", "If the air conditioner or the water heater breaks, who is responsible for the repair?",
                wrong("房客负责", "The tenant", narrate("合同上写着：由房东负责维修。", "The contract says the landlord is responsible for repairs.")),
                wrong("邻居负责", "The neighbors", narrate("合同上写着：由房东负责维修。", "The contract says the landlord is responsible for repairs.")),
                right("房东负责", "The landlord")
            ),
            say(.wang, "对对对，东西坏了就找我，我负责！……可能要等几天。", "Yes, yes: if something breaks, come to me. I'm responsible! ...It might take a few days."),
            pick(
                .wang, "没问题吧？在这儿签字！", "All good? Sign here!",
                option("好，我签字。", "OK, I'll sign.")
            ),
            .document(.contract(signing: true)),
            say(.wang, "好啦！这是钥匙……钥匙呢？啊，在我口袋里！给你！", "Done! Here's the key... where's the key? Ah, in my pocket! Here you go!"),
            flag(.q7Sign),
            say(.wang, "从今天起，你就是我的房客了！", "From today, you're my tenant!"),
            say(.wang, "对了，沙发、衣柜、书桌和窗帘要自己买。去家具店找陈师傅吧！", "Oh, and you'll need to buy a sofa, a wardrobe, a desk and curtains yourself. Go and see Master Chen at the furniture shop!"),
            say(.wang, "我去社区花园找张奶奶聊天。有事就去花园找我！", "I'm off to the community garden to chat with Grandma Zhang. If you need anything, find me in the garden!")
        ]
    }

    // MARK: - In the garden, once the player has signed

    static func wangInGarden(_ state: VillageState) -> [VillageBeat] {
        guard state.home == .a else {
            return [
                say(.wang, "哟，是林女士的房客！她的公寓很干净吧？", "Oh, it's Ms. Lin's tenant! Her apartment is very clean, isn't it?"),
                say(.wang, "我的公寓还在出租。你有朋友想租房吗？", "My apartment is still for rent. Do you have any friends who want to rent a place?")
            ]
        }
        if state.has(.q9Ac), !state.has(.q9Contact) {
            let hint = say(.wang, "嗯？我没听懂。家里什么东西坏了吗？", "Hm? I didn't follow. Is something broken at home?")
            return [
                say(.wang, "哟，是你！住得怎么样？", "Oh, it's you! How are you settling in?"),
                quiz(
                    .narrator, "空调坏了。你怎么告诉房东？", "The air conditioner is broken. How do you tell your landlord?",
                    right("王叔，空调坏了，需要维修。", "Uncle Wang, the air conditioner is broken and needs repairing."),
                    wrong("王叔，空调很好，不用维修。", "Uncle Wang, the air conditioner is fine and needs no repairs.", hint),
                    wrong("王叔，我想买一个空调。", "Uncle Wang, I'd like to buy an air conditioner.", hint)
                ),
                say(.wang, "空调坏了？哎呀！别着急，我负责，我负责！", "The air conditioner is broken? Oh dear! Don't worry, I'm responsible, I'm responsible!"),
                say(.wang, "我马上联系刘师傅……他的电话……我写在哪儿了呢？", "I'll contact Master Liu right away... his number... where did I write it down?"),
                say(.zhang, "老王！刘师傅就在青瓦路上，红灯笼的旁边！", "Old Wang! Master Liu is right there on Qingwa Road, next to the red lantern!"),
                say(.wang, "对对对！你帮我去找他，好不好？就说王叔请他来检查空调。", "Yes, yes, yes! Could you go and find him for me? Just say Uncle Wang is asking him to come and check the air conditioner."),
                flag(.q9Contact)
            ]
        }
        if state.has(.q9Contact), !state.has(.q9Find) {
            return [say(.wang, "刘师傅在青瓦路上，红灯笼的旁边。快去吧！", "Master Liu is on Qingwa Road, next to the red lantern. Off you go!")]
        }
        if quest(state) > VillageQuests.count {
            return [
                say(.wang, "住得满意吧？有空来花园喝茶！", "Happy at home, I hope? Come and have tea in the garden when you're free!"),
                say(.wang, "……我的茶杯呢？", "...Where's my teacup?")
            ]
        }
        return [
            say(.wang, "住得怎么样？有事就来花园找我。", "How are you settling in? If you need anything, find me here in the garden."),
            say(.wang, "……我的茶杯呢？", "...Where's my teacup?")
        ]
    }

    // MARK: - Quest 10

    static func wangVisits(_ state: VillageState) -> [VillageBeat] {
        if state.has(.q10Landlord) {
            return [say(.wang, "这么干净的公寓，我都不想走了！哈哈！", "With the apartment this clean, I don't even want to leave! Haha!")]
        }
        return [
            say(.wang, "我来看看我的新房客！哇——这是我的公寓吗？这么干净！", "I've come to see my new tenant! Wow... is this my apartment? It's so clean!"),
            say(.wang, "沙发、书桌、窗帘……比我住的时候漂亮多了！", "A sofa, a desk, curtains... it's far nicer than when I lived here!"),
            pick(
                .wang, "搬家辛苦了。住得满意吗？", "Moving is hard work. Are you happy here?",
                option("很满意！谢谢王叔。", "Very happy! Thank you, Uncle Wang.", say(.wang, "满意就好，满意就好！", "As long as you're happy, I'm happy!")),
                option("很满意，就是空调……", "Very happy. It's just the air conditioner...", say(.wang, "哈哈哈！下次坏了，我一定马上联系刘师傅！", "Hahaha! Next time it breaks, I'll contact Master Liu straight away, I promise!"))
            ),
            say(.wang, "欢迎入住青瓦小区！以后我们就是邻居了。", "Welcome to Qingwa Community! From now on, we're neighbors."),
            flag(.q10Landlord),
            .effect(.finish)
        ]
    }
}
