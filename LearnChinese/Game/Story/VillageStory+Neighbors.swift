//
//  VillageStory+Neighbors.swift
//  LearnChinese
//
//  The people of Qingwa Community: Grandma Zhang, who knows everything; Master Liu, who fixes everything;
//  the old man at the chess table; and the kid on the street.
//

import Foundation

nonisolated extension VillageStory {
    // MARK: - Grandma Zhang

    static func neighbor(_ state: VillageState) -> [VillageBeat] {
        if state.home == .a, state.has(.q9Contact), !state.has(.q9Find) {
            return [say(.zhang, "找刘师傅？他就在青瓦路上，红灯笼的旁边。快去吧！", "Looking for Master Liu? He's right there on Qingwa Road, next to the red lantern. Off you go!")]
        }

        switch quest(state) {
        case ...4:
            return [
                say(.zhang, "哎哟，新面孔！你是来看房的吧？", "Oh my, a new face! You're here to view apartments, aren't you?"),
                say(.zhang, "我是张奶奶，在这个小区住了四十年了。", "I'm Grandma Zhang. I've lived in this community for forty years."),
                say(.zhang, "你先去看公寓，看完再来花园找我。我什么都告诉你！", "Go and see the apartments first, then come and find me in the garden. I'll tell you everything!")
            ]
        case 5:
            return neighborhoodTalk()
        case 6:
            return [
                say(.zhang, "决定了吗？决定了就去找房东商量。", "Have you decided? Once you have, go and talk it over with the landlord."),
                say(.zhang, "记住，老王那儿，价格可以商量！", "Remember: with Old Wang, the price is negotiable!")
            ]
        case 7:
            return [say(.zhang, "要签合同了？签字以前要看清楚哦！", "About to sign the contract? Read it carefully before you sign!")]
        case 8...10:
            return [
                say(.zhang, "新邻居！搬家累不累？", "My new neighbor! Is the move wearing you out?"),
                say(.zhang, "家里缺什么，就去陈师傅的家具店。告诉他是张奶奶让你去的！", "Whatever your home is missing, go to Master Chen's furniture shop. Tell him Grandma Zhang sent you!")
            ]
        default:
            return [
                say(.zhang, "住得满意吗？我就知道你会喜欢我们小区。", "Happy in your new home? I knew you'd like our community."),
                say(.zhang, "有空就来花园坐坐。我们是邻居嘛！", "Come and sit in the garden whenever you're free. We're neighbors, after all!")
            ]
        }
    }

    private static func neighborhoodTalk() -> [VillageBeat] {
        [
            say(.zhang, "哎哟，是你呀！听说你看了老王和林女士的公寓？", "Oh my, it's you! I hear you've been to see Old Wang's and Ms. Lin's apartments?"),
            say(.zhang, "我是张奶奶，在这个小区住了四十年。这里的事，我都知道！", "I'm Grandma Zhang. I've lived in this community for forty years. I know everything that goes on here!"),
            topics(
                .zhang, "以后我们可能是邻居了。你想问什么？", "We may be neighbors soon. What would you like to ask?",
                option(
                    "这里安全吗？", "Is it safe here?",
                    say(.zhang, "很安全！晚上有保安，邻居们也都认识。", "Very safe! There's a guard at night, and the neighbors all know one another."),
                    say(.zhang, "四十年了，我家从来没丢过东西。", "In forty years, nothing has ever gone missing from my home.")
                ),
                option(
                    "周围有什么？", "What is there around here?",
                    say(.zhang, "周围什么都有：超市、菜市场、医院，走路五分钟就到。", "There's everything around here: a supermarket, a food market, a hospital, all five minutes' walk away."),
                    say(.zhang, "这个花园也是我们小区的。早上可以来打太极！", "This garden belongs to our community too. You can come and do tai chi in the morning!")
                ),
                option(
                    "交通方便吗？", "Is transport convenient?",
                    say(.zhang, "方便！路口就有地铁站。", "It is! There's a subway station right at the corner."),
                    say(.zhang, "不过早上八点的地铁很拥挤。你要早一点儿出门。", "But the subway is very crowded at eight in the morning. You'll need to leave a little early.")
                )
            ),
            say(.zhang, "再告诉你两件事。别说是我说的……", "Let me tell you two more things. You didn't hear them from me..."),
            say(.zhang, "老王人很好，房租也可以商量。可是他什么都忘，东西坏了，维修要等很久。", "Old Wang is a good man, and his rent is negotiable. But he forgets everything. When something breaks, you wait a long time for the repair."),
            say(.zhang, "林女士很严格，房租一分钱也不能少。可是她很负责，有问题马上解决。", "Ms. Lin is strict, and she won't take a cent off the rent. But she is very responsible. Problems get solved at once."),
            quiz(
                .narrator, "张奶奶说，早上的地铁怎么样？", "According to Grandma Zhang, what is the subway like in the morning?",
                wrong("很安静", "Very quiet", say(.zhang, "不是不是！早上人太多了，很拥挤！", "No, no! There are far too many people in the morning. It's very crowded!")),
                right("很拥挤", "Very crowded"),
                wrong("很干净", "Very clean", say(.zhang, "不是不是！早上人太多了，很拥挤！", "No, no! There are far too many people in the morning. It's very crowded!"))
            ),
            quiz(
                .narrator, "哪位房东很负责，有问题马上解决？", "Which landlord is very responsible and solves problems at once?",
                wrong("王叔", "Uncle Wang", say(.zhang, "老王？他人好，可是什么都忘。负责的是林女士。", "Old Wang? He's kind, but he forgets everything. The responsible one is Ms. Lin.")),
                right("林女士", "Ms. Lin")
            ),
            say(.zhang, "两套公寓都不错，周围的环境也都好。", "Both apartments are nice, and the surroundings are good for both."),
            say(.zhang, "住哪儿，你自己决定吧！决定了就去找房东。", "Where you live is for you to decide! Once you've decided, go and see the landlord."),
            flag(.q5Neighbor)
        ]
    }

    // MARK: - Master Liu

    static func repairmanOnStreet(_ state: VillageState) -> [VillageBeat] {
        if state.home == .a, state.has(.q9Contact), !state.has(.q9Find) {
            let hint = say(.liu, "嗯？王叔的公寓里，什么东西坏了？", "Hm? What's broken in Uncle Wang's apartment?")
            return [
                say(.liu, "我是刘师傅。什么东西坏了？", "I'm Master Liu. What's broken?"),
                quiz(
                    .narrator, "告诉刘师傅你的问题。", "Tell Master Liu what the problem is.",
                    wrong("我家的洗衣机坏了。", "My washing machine is broken.", hint),
                    wrong("我想租房。", "I'd like to rent a home.", hint),
                    right("我家的空调坏了，王叔请您来检查一下。", "My air conditioner is broken. Uncle Wang would like you to come and check it.")
                ),
                say(.liu, "空调啊，小问题。地址是青瓦路1号，对吧？", "The air conditioner, eh? Easy. The address is 1 Qingwa Road, right?"),
                say(.liu, "我马上到。你先回家等我。", "I'll be right there. Go home and wait for me."),
                flag(.q9Find)
            ]
        }
        return [
            say(.liu, "我是刘师傅。空调、热水器、洗衣机，我都会维修。", "I'm Master Liu. Air conditioners, water heaters, washing machines: I repair them all."),
            say(.liu, "东西坏了，就联系我！", "If something breaks, get in touch with me!")
        ]
    }

    static func repairmanAtHome(_ state: VillageState) -> [VillageBeat] {
        [
            say(.liu, "你回来了。我检查一下空调……", "You're back. Let me check the air conditioner..."),
            narrate("刘师傅打开空调，看了看里面。", "Master Liu opens up the air conditioner and looks inside."),
            say(.liu, "找到了，有一根线松了。……好了！", "Found it. A wire has come loose. ...There!"),
            narrate("空调又吹出凉风了。", "Cool air flows from the air conditioner again."),
            say(.liu, "维修的费用由房东付，你不用付款。", "The landlord pays the repair costs. You don't need to pay."),
            quiz(
                .liu, "下次家里的东西坏了，你应该先联系谁？", "Next time something at home breaks, who should you contact first?",
                wrong("邻居", "The neighbors", say(.liu, "不对。合同上写着：房东负责维修。先联系房东。", "No. The contract says the landlord is responsible for repairs. Contact the landlord first.")),
                right("房东", "The landlord"),
                wrong("中介", "The agent", say(.liu, "不对。合同上写着：房东负责维修。先联系房东。", "No. The contract says the landlord is responsible for repairs. Contact the landlord first."))
            ),
            say(.liu, "对。冰箱、热水器、洗衣机坏了，也可以找我。再见！", "Right. If the fridge, the water heater or the washing machine breaks, you can call me too. Goodbye!"),
            flag(.q9Repair),
            me("空调修好了。现在可以打开搬家的箱子，打扫一下了。", "The air conditioner is fixed. Now I can unpack the moving boxes and clean up a bit.")
        ]
    }

    // MARK: - Passers-by

    static func grandpa(_ state: VillageState) -> [VillageBeat] {
        [
            say(.grandpa, "嘘……下棋的时候要安静。", "Shh... one must be quiet during a game of chess."),
            say(.grandpa, "年轻人，你会下棋吗？下次我教你。", "Young one, do you play chess? I'll teach you next time.")
        ]
    }

    static func kid(_ state: VillageState) -> [VillageBeat] {
        if quest(state) == 1 {
            return [
                say(.kid, "你好！你是新来的吗？", "Hi! Are you new here?"),
                say(.kid, "出租广告在布告栏上，就在那边！", "The rental ads are on the notice board, right over there!")
            ]
        }
        if !state.hasSigned {
            return [say(.kid, "你找到公寓了吗？我家也在这个小区！", "Have you found an apartment yet? My home is in this community too!")]
        }
        return [say(.kid, "你是我们的新邻居！欢迎欢迎！", "You're our new neighbor! Welcome, welcome!")]
    }
}
