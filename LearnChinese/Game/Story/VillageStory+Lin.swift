//
//  VillageStory+Lin.swift
//  LearnChinese
//
//  Ms. Lin, landlord of apartment B: precise, punctual, and not interested in haggling.
//

import Foundation

nonisolated extension VillageStory {
    // MARK: - In apartment B, before the contract is signed

    static func linAtHome(_ state: VillageState) -> [VillageBeat] {
        switch quest(state) {
        case ...4:
            if !state.has(.q4Meet) { return linWelcome() }
            if !state.has(.q4Study) {
                return [say(.lin, "书房在走廊的右边。请先去参观，然后回来找我。", "The study is to the right of the hallway. Please look around it first, then come back to me.")]
            }
            return linComparison()
        case 5:
            return [say(.lin, "想好了再来找我。请不要迟到。", "Come back to me when you have made up your mind. Please don't be late.")]
        case 6:
            if state.apartment == .a {
                return [say(.lin, "听说你选择了王先生的公寓。没关系。祝你好运。", "I hear you chose Mr. Wang's apartment. That's fine. Good luck.")]
            }
            return state.has(.q6Decide) ? linNegotiation() : linDecision()
        default:
            if state.apartment == .a {
                return [say(.lin, "签合同以前，请认真看每一条。这是我的建议。", "Before you sign a contract, read every clause carefully. That is my advice.")]
            }
            return linContract(state)
        }
    }

    private static func linWelcome() -> [VillageBeat] {
        [
            say(.lin, "你好。你迟到了两分钟。", "Hello. You are two minutes late."),
            say(.lin, "我姓林，是这套公寓的房东。我的时间不多，我们开始吧。", "My surname is Lin, and I am the landlord of this apartment. I don't have much time, so let's begin."),
            say(.lin, "客厅很宽敞。窗户朝南，所以非常明亮。", "The living room is spacious. The windows face south, so it is very bright."),
            say(.lin, "这里晚上也很安静。我不喜欢吵。", "It is also very quiet here at night. I don't like noise."),
            quiz(
                .lin, "我刚才说了：客厅为什么明亮？", "As I just said: why is the living room bright?",
                wrong("因为灯很多。", "Because there are many lamps.", say(.lin, "请认真听。窗户朝南，所以明亮。", "Please listen carefully. The windows face south, so it is bright.")),
                wrong("因为面积很小。", "Because the area is small.", say(.lin, "请认真听。窗户朝南，所以明亮。", "Please listen carefully. The windows face south, so it is bright.")),
                right("因为窗户朝南。", "Because the windows face south.")
            ),
            topics(
                .lin, "你有什么问题，现在可以问。", "If you have questions, you may ask them now.",
                option(
                    "这是几楼？", "Which floor is this?",
                    say(.lin, "三楼。楼层不高，而且有电梯，搬家很方便。", "The third floor. It is not a high floor, and there is an elevator, so moving in is convenient.")
                ),
                option(
                    "可以有室友吗？", "Can I have a roommate?",
                    say(.lin, "不可以。合同上写得很清楚：只能一个人住。", "No. The contract is very clear: one person only."),
                    say(.lin, "墙上有《房客规定》，请看一下。", "The Tenant Rules are on the wall. Please read them.")
                ),
                option(
                    "厨房和卫生间怎么样？", "What are the kitchen and the bathroom like?",
                    say(.lin, "都是新的，非常干净。", "Both are new, and very clean."),
                    say(.lin, "冰箱、微波炉、洗衣机、热水器都有。请保持干净。", "There is a fridge, a microwave, a washing machine and a water heater. Please keep them clean.")
                )
            ),
            say(.lin, "走廊的右边还有一间书房。请自己去参观，然后回来找我。", "There is also a study to the right of the hallway. Please look around it yourself, then come back to me."),
            flag(.q4Meet)
        ]
    }

    private static func linComparison() -> [VillageBeat] {
        [
            say(.lin, "看完了？书房很适合工作和学习。", "Finished? The study is well suited to working and studying."),
            say(.lin, "小李说，你也看了王先生的公寓。你可以比较一下。", "Xiao Li says you also viewed Mr. Wang's apartment. You may compare the two."),
            quiz(
                .lin, "哪一套公寓更宽敞？", "Which apartment is more spacious?",
                wrong("公寓A", "Apartment A", say(.lin, "不对。公寓A只有45平方米，我这套有70平方米。", "Incorrect. Apartment A is only 45 square metres. Mine is 70.")),
                right("公寓B", "Apartment B")
            ),
            quiz(
                .lin, "哪一套公寓的房租更便宜？", "Which apartment has the cheaper rent?",
                right("公寓A", "Apartment A"),
                wrong("公寓B", "Apartment B", say(.lin, "不对。我这里每月3200元。好公寓不便宜。", "Incorrect. Mine is 3,200 yuan a month. A good apartment is not cheap."))
            ),
            say(.lin, "对。我的公寓不便宜，但是宽敞、明亮、安静。", "Correct. My apartment is not cheap, but it is spacious, bright and quiet."),
            say(.lin, "租哪一套，你自己决定。决定以前，可以问问邻居，他们了解这个小区。", "Which one you rent is your decision. Before you decide, you could ask the neighbors. They know this community well."),
            flag(.q4Compare)
        ]
    }

    // MARK: - Quest 6

    private static func linDecision() -> [VillageBeat] {
        [
            pick(
                .lin, "你来了。决定了吗？", "You are here. Have you decided?",
                option("我想租这套公寓。", "I'd like to rent this apartment.", then: [
                    .effect(.choose(.b)),
                    .effect(.rent(VillageApartment.b.listedRent)),
                    flag(.q6Decide),
                    say(.lin, "很好的选择。我喜欢决定得快的人。", "A very good choice. I like people who decide quickly.")
                ] + linNegotiation()),
                option("我还要再想想。", "I need to think about it some more.", say(.lin, "可以。想好了再来。", "Very well. Come back when you have decided."))
            )
        ]
    }

    private static func linNegotiation() -> [VillageBeat] {
        [
            quiz(
                .narrator, "你想问房租能不能便宜一点儿。怎么说最有礼貌？", "You want to ask if the rent could be a little lower. What is the most polite way to say it?",
                right("林女士，房租可以商量吗？", "Ms. Lin, is the rent open to discussion?"),
                wrong("房租太贵了，我不付！", "The rent is too high. I won't pay it!", say(.lin, "请注意礼貌。", "Mind your manners, please.")),
                wrong("林女士，你的公寓不好。", "Ms. Lin, your apartment is not good.", say(.lin, "请注意礼貌。", "Mind your manners, please."))
            ),
            say(.lin, "房租不能商量。每月3200元，这个价格很合适。", "The rent is not open to discussion. 3,200 yuan a month is a fair price."),
            pick(
                .lin, "但是租期可以商量。你想租多久？", "The lease term, however, can be discussed. How long would you like to rent for?",
                option("我想租一年。", "I'd like to rent for a year.", then: [
                    .effect(.lease(months: 12)),
                    say(.lin, "很好。租一年的话，网费由我来付。", "Very good. For a one-year lease, I will pay for the internet.")
                ]),
                option("我想先租半年。", "I'd like to rent for half a year first.", then: [
                    .effect(.lease(months: 6)),
                    say(.lin, "可以。半年以后，我们可以再签。", "Very well. After six months we can sign again.")
                ])
            ),
            say(.lin, "押金是两个月的房租，一共6400元。", "The deposit is two months' rent: 6,400 yuan in total."),
            say(.lin, "退租的时候，公寓干净、家具没坏，押金全部还给你。", "When you end the lease, if the apartment is clean and the furniture undamaged, the whole deposit is returned to you."),
            quiz(
                .narrator, "你想知道水和电的钱谁付。应该问什么？", "You want to know who pays for water and electricity. What should you ask?",
                wrong("面积怎么算？", "How is the area worked out?", narrate("面积是公寓的大小。水和电的钱叫“水电费”。", "面积 is the size of the apartment. The money for water and electricity is called 水电费.")),
                right("水电费怎么算？", "How do the water and electricity bills work?"),
                wrong("押金怎么算？", "How does the deposit work?", narrate("押金已经说过了。水和电的钱叫“水电费”。", "The deposit has been covered already. The money for water and electricity is called 水电费."))
            ),
            say(.lin, "水电费由房客自己付。没有别的费用。", "The tenant pays the water and electricity bills. There are no other fees."),
            say(.lin, "房租每月一号付款。请准时。", "Rent is to be paid on the first of every month. Please be on time."),
            quiz(
                .lin, "请再说一次：押金一共多少？", "Say it once more, please: how much is the deposit in total?",
                wrong("3200元", "3,200 yuan", say(.lin, "不对。两个月的房租：3200乘以2。", "Incorrect. Two months' rent: 3,200 times 2.")),
                right("6400元", "6,400 yuan"),
                wrong("1800元", "1,800 yuan", say(.lin, "不对。两个月的房租：3200乘以2。", "Incorrect. Two months' rent: 3,200 times 2."))
            ),
            .effect(.deposit(6400)),
            say(.lin, "很好。合同我已经准备好了。你准备好了，就来找我签字。", "Very good. I have the contract ready. When you are ready, come to me to sign."),
            flag(.q6Negotiate)
        ]
    }

    // MARK: - Quest 7

    private static func linContract(_ state: VillageState) -> [VillageBeat] {
        let year = state.leaseMonths >= 12
        let leaseHint = narrate("再看看合同：“租期：\(year ? "一年" : "半年")”。", "Look at the contract again: 租期：\(year ? "一年" : "半年").")
        return [
            say(.lin, "合同在这里。请认真看，每一条都很重要。", "Here is the contract. Please read it carefully. Every clause matters."),
            .document(.contract(signing: false)),
            flag(.q7Read),
            quiz(
                .lin, "合同上的租期是多久？", "How long is the lease term in the contract?",
                year ? right("一年", "One year") : wrong("一年", "One year", leaseHint),
                year ? wrong("半年", "Half a year", leaseHint) : right("半年", "Half a year"),
                wrong("两年", "Two years", leaseHint)
            ),
            quiz(
                .lin, "空调、热水器坏了，谁负责维修？", "If the air conditioner or the water heater breaks, who is responsible for the repair?",
                right("房东负责", "The landlord"),
                wrong("房客负责", "The tenant", say(.lin, "不对。合同上写着：由房东负责维修。", "Incorrect. The contract says the landlord is responsible for repairs.")),
                wrong("中介负责", "The agent", say(.lin, "不对。合同上写着：由房东负责维修。", "Incorrect. The contract says the landlord is responsible for repairs."))
            ),
            say(.lin, "对。东西坏了，请联系我。我负责。", "Correct. If something breaks, contact me. I am responsible."),
            pick(
                .lin, "没有问题的话，请签字。", "If you have no questions, please sign.",
                option("好，我签字。", "OK, I'll sign.")
            ),
            .document(.contract(signing: true)),
            say(.lin, "很好。这是钥匙。请不要弄丢。", "Very good. Here is the key. Please do not lose it."),
            flag(.q7Sign),
            say(.lin, "这套公寓没有沙发、衣柜、书桌和窗帘，你需要自己买。", "This apartment has no sofa, wardrobe, desk or curtains. You will need to buy them yourself."),
            say(.lin, "陈师傅的家具店不错。我就住在青瓦路上，有问题请联系我。", "Master Chen's furniture shop is good. I live right here on Qingwa Road. If there is a problem, contact me.")
        ]
    }

    // MARK: - On the street, once the player has signed

    static func linOnStreet(_ state: VillageState) -> [VillageBeat] {
        guard state.home == .b else {
            return [say(.lin, "你好。听说你住在王先生那里。……祝你好运。", "Hello. I hear you are living at Mr. Wang's. ...Good luck.")]
        }
        if state.has(.q9Ac), !state.has(.q9Contact) {
            let hint = say(.lin, "我没听懂。请说清楚：什么东西坏了？", "I did not follow. Please be clear: what is broken?")
            return [
                say(.lin, "你好。有什么事吗？", "Hello. Is something the matter?"),
                quiz(
                    .narrator, "空调坏了。你怎么告诉房东？", "The air conditioner is broken. How do you tell your landlord?",
                    wrong("林女士，空调很好，不用维修。", "Ms. Lin, the air conditioner is fine and needs no repairs.", hint),
                    right("林女士，空调坏了，需要维修。", "Ms. Lin, the air conditioner is broken and needs repairing."),
                    wrong("林女士，我想买一个空调。", "Ms. Lin, I'd like to buy an air conditioner.", hint)
                ),
                say(.lin, "空调坏了？我知道了。维修由我负责。", "The air conditioner is broken? Understood. The repair is my responsibility."),
                say(.lin, "（打电话）刘师傅吗？青瓦路4号，空调需要检查。现在。谢谢。", "(On the phone) Master Liu? 4 Qingwa Road. An air conditioner needs checking. Now. Thank you."),
                flag(.q9Contact),
                say(.lin, "我已经联系刘师傅了，他马上到。请回家等他。", "I have contacted Master Liu, and he will be there right away. Please go home and wait for him."),
                flag(.q9Find)
            ]
        }
        if quest(state) > VillageQuests.count {
            return [say(.lin, "你好。公寓保持得很干净。请继续。", "Hello. You are keeping the apartment very clean. Carry on.")]
        }
        return [say(.lin, "你好。房租每月一号付款，请不要忘记。", "Hello. Rent is to be paid on the first of every month. Please don't forget.")]
    }

    // MARK: - Quest 10

    static func linVisits(_ state: VillageState) -> [VillageBeat] {
        if state.has(.q10Landlord) {
            return [say(.lin, "很好。请继续保持。", "Very good. Keep it this way, please.")]
        }
        return [
            say(.lin, "我来检查一下。……很干净。很好。", "I have come to inspect. ...Very clean. Very good."),
            say(.lin, "家具放得很整齐，窗帘的颜色也合适。", "The furniture is neatly arranged, and the color of the curtains is suitable too."),
            pick(
                .lin, "搬家很累吧。住得满意吗？", "Moving must have been tiring. Are you satisfied here?",
                option("很满意！谢谢您。", "Very satisfied! Thank you.", say(.lin, "很好。", "Very good.")),
                option("很满意。这里又安静又明亮。", "Very satisfied. It's so quiet and bright here.", say(.lin, "当然。", "Naturally."))
            ),
            say(.lin, "（微笑）欢迎入住青瓦小区。你是一位很好的房客。", "(She smiles.) Welcome to Qingwa Community. You are a very good tenant."),
            flag(.q10Landlord),
            .effect(.finish)
        ]
    }
}
