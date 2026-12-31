//
//  VillageStory+Agent.swift
//  LearnChinese
//
//  Xiao Li, the rental agent: helpful, and never stops talking.
//

import Foundation

nonisolated extension VillageStory {
    static func agent(_ state: VillageState) -> [VillageBeat] {
        switch quest(state) {
        case 1:
            [
                say(.li, "欢迎欢迎！你想租房吗？", "Welcome, welcome! Are you looking to rent a place?"),
                say(.li, "外面的布告栏上有出租广告。你先去看看，看完再来找我！", "There are rental ads on the notice board outside. Have a look first, then come back to me!")
            ]
        case 2:
            agentInterview()
        case 3:
            [
                say(.li, "公寓A看了吗？出门往左走就到了。", "Have you seen apartment A yet? Go out the door and turn left."),
                say(.li, "王叔人很好，就是家里有点儿乱。你别笑他！", "Uncle Wang is a lovely man. His place is just a little messy. Don't laugh at him!")
            ]
        case 4:
            [
                say(.li, "公寓B在家具店的右边。", "Apartment B is to the right of the furniture shop."),
                say(.li, "房东林女士很认真。你千万别迟到！", "The landlord, Ms. Lin, is very serious. Whatever you do, don't be late!")
            ]
        case 5:
            [
                say(.li, "想了解周围的环境？去社区花园问问张奶奶，她什么都知道！", "Want to know about the area around here? Ask Grandma Zhang in the community garden. She knows everything!"),
                say(.li, "花园就在布告栏旁边，圆门的后面。", "The garden is right next to the notice board, behind the round gate.")
            ]
        case 6:
            [
                say(.li, "两套公寓都看完了？选择哪一套，你自己决定。", "Seen both apartments? Which one you choose is your decision."),
                say(.li, "决定以后，去找那位房东商量房租。记住，要有礼貌！", "Once you've decided, go to that landlord and discuss the rent. Remember: be polite!")
            ]
        case 7:
            [
                say(.li, "要签合同了？太好了！", "You're about to sign the contract? Wonderful!"),
                say(.li, "签字以前，一定要看清楚租期和押金。这是我的工作经验！", "Before you sign, read the lease term and the deposit carefully. That's my professional experience talking!")
            ]
        case 8...10:
            [
                say(.li, "听说你租到公寓了？恭喜恭喜！", "I hear you've got your apartment? Congratulations!"),
                say(.li, "入住以后有问题，先联系房东。房东不管，再来找我！", "If there's a problem after you move in, contact your landlord first. If the landlord won't deal with it, come to me!")
            ]
        default:
            [
                say(.li, "住得满意吗？太好了！", "Happy with your new home? Wonderful!"),
                say(.li, "你的朋友想租房的话，一定要告诉我。我给他们找最合适的公寓！", "If your friends want to rent a place, be sure to tell me. I'll find them the most suitable apartment!")
            ]
        }
    }

    private static func agentInterview() -> [VillageBeat] {
        [
            say(.li, "欢迎欢迎！请坐，请坐！", "Welcome, welcome! Sit down, sit down!"),
            say(.li, "我是小李，是这里的中介。青瓦路的每一套公寓，我都知道！", "I'm Xiao Li, the agent here. I know every single apartment on Qingwa Road!"),
            pick(
                .li, "你是来租房的，对吧？", "You're here to rent a place, right?",
                option("对，我看到了外面的出租广告。", "Yes, I saw the rental ads outside."),
                option("对，我刚到这个城市。", "Yes, I've just arrived in this city.")
            ),
            say(.li, "太好了！找我就对了！", "Wonderful! You've come to the right person!"),
            pick(
                .li, "先说说你的要求。你一个人住，还是和室友一起住？", "First, tell me what you need. Will you live alone, or with a roommate?",
                option(
                    "我一个人住。", "I'll live alone.",
                    say(.li, "一个人住好啊，安静，自由！", "Living alone is great. Quiet, and free!")
                ),
                option(
                    "我可能会找一个室友。", "I might find a roommate.",
                    say(.li, "有室友可以一起付房租，也不错！不过有的房东不喜欢，我们以后再说。", "With a roommate you can share the rent. Not bad! Some landlords don't like it, though. We'll come back to that.")
                )
            ),
            pick(
                .li, "那对你来说，什么最重要？价格、环境，还是交通？", "So what matters most to you: the price, the surroundings, or transport?",
                option(
                    "价格。我想找便宜一点儿的。", "The price. I'd like something a bit cheaper.",
                    say(.li, "明白！公寓A的价格很合适，房租不贵。", "Got it! Apartment A is well priced. The rent isn't high.")
                ),
                option(
                    "环境。我喜欢安静的地方。", "The surroundings. I like quiet places.",
                    say(.li, "明白！公寓B的环境特别好，又安静又干净。", "Got it! Apartment B has lovely surroundings: quiet and clean.")
                ),
                option(
                    "交通。我每天要上班。", "Transport. I go to work every day.",
                    say(.li, "明白！这个小区的交通很方便，两套公寓都可以。", "Got it! Transport in this neighborhood is very convenient. Either apartment would work.")
                )
            ),
            say(.li, "我看啊，广告上的两套公寓都很合适。离这儿很近，看房也方便。", "If you ask me, both apartments in the ads are suitable. They're very close, so viewing them is convenient too."),
            quiz(
                .narrator, "“合适”是什么意思？", "What does 合适 mean?",
                wrong("", "expensive", say(.li, "不是这个意思。合适的公寓，就是你住起来正好的公寓。", "That's not it. A 合适 apartment is one that is just right for you.")),
                right("", "suitable"),
                wrong("", "far away", say(.li, "不是这个意思。合适的公寓，就是你住起来正好的公寓。", "That's not it. A 合适 apartment is one that is just right for you."))
            ),
            quiz(
                .li, "我说得太快了吗？考考你：公寓A和公寓B，哪一套的价格更低？", "Am I talking too fast? Quick check: apartment A or apartment B, which one has the lower price?",
                right("公寓A", "Apartment A"),
                wrong("公寓B", "Apartment B", say(.li, "不对不对。公寓A每月1800元，公寓B每月3200元。", "No, no. Apartment A is 1,800 yuan a month. Apartment B is 3,200."))
            ),
            say(.li, "对！好，我现在就给两位房东打电话。", "Right! OK, I'll phone both landlords right now."),
            say(.li, "你先去看公寓A。房东姓王，大家都叫他王叔。出门往左走就到了。", "View apartment A first. The landlord's surname is Wang. Everyone calls him Uncle Wang. Go out the door and turn left."),
            say(.li, "看房的时候要多看、多问。看完A，再去看公寓B！", "When you view a place, look at everything and ask lots of questions. After A, go and see apartment B!"),
            flag(.q2Agent)
        ]
    }
}
