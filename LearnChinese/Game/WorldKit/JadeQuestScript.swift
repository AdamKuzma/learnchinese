enum JadeQuestScript {
    static func line(_ key: String) -> JadeLine {
        switch key {
        case "liAsk":
            return JadeLine(
                "李明，那间空着的小屋以前是谁住的？我想在这儿安顿下来。",
                "Lǐ Míng, nà jiān kòngzhe de xiǎowū yǐqián shì shéi zhù de? Wǒ xiǎng zài zhèr āndùn xiàlai.",
                "Li Ming, who used to live in that empty cottage? I’d like to settle down here.")
        case "li":
            return JadeLine(
                "我认识以前的房主。那间房子已经很久没人住了。房子虽然有点旧，但是位置不错。你最好先检查一下里面的情况。看看哪些家具损坏了，再去找周建国。",
                "Wǒ rènshi yǐqián de fángzhǔ. Nà jiān fángzi yǐjīng hěn jiǔ méi rén zhù le. Fángzi suīrán yǒudiǎn jiù, dànshì wèizhi búcuò. Nǐ zuìhǎo xiān jiǎnchá yíxià lǐmiàn de qíngkuàng. Kànkan nǎxiē jiājù sǔnhuài le, zài qù zhǎo Zhōu Jiànguó.",
                "I know the former owner. Nobody’s lived there in a long time. It’s a bit old, but the location’s good. You’d better check inside first. See which pieces of furniture are damaged, then go see Zhou Jianguo.")
        case "floor":
            return JadeLine(
                "这几块地板都裂了，踩上去还会响。",
                "Zhè jǐ kuài dìbǎn dōu liè le, cǎi shàngqu hái huì xiǎng.",
                "These floorboards are cracked. They creak when I step on them, too.")
        case "chair":
            return JadeLine(
                "一条椅子腿断了，没法坐了。",
                "Yì tiáo yǐzi tuǐ duàn le, méi fǎ zuò le.",
                "One chair leg has snapped. I can’t sit on it.")
        case "table":
            return JadeLine(
                "桌面裂了一道大缝。",
                "Zhuōmiàn liè le yí dào dà fèng.",
                "There’s a wide crack in the tabletop.")
        case "bed":
            return JadeLine(
                "床板断了两块，得换掉。",
                "Chuángbǎn duàn le liǎng kuài, děi huàn diào.",
                "Two bed slats are broken. They’ll need replacing.")
        case "wall":
            return JadeLine(
                "墙上有个洞，风都吹进来了。",
                "Qiáng shang yǒu ge dòng, fēng dōu chuī jìnlai le.",
                "The wind’s blowing in through a hole in the wall.")
        case "zhouAsk":
            return JadeLine(
                "周师傅，小屋里的家具坏了，您能帮我修理一下吗？",
                "Zhōu shīfu, xiǎowū lǐ de jiājù huài le, nín néng bāng wǒ xiūlǐ yíxià ma?",
                "Mr. Zhou, the furniture in the cottage is broken. Could you help me fix it?")
        case "zhou":
            return JadeLine(
                "修理这些东西倒是不难，不过你打算花多少钱？如果预算有限，自己找材料也能节省不少钱。可别为了省钱就不管质量啊！你觉得呢？",
                "Xiūlǐ zhèxiē dōngxi dàoshi bù nán, búguò nǐ dǎsuàn huā duōshao qián? Rúguǒ yùsuàn yǒuxiàn, zìjǐ zhǎo cáiliào yě néng jiéshěng bù shǎo qián. Kě bié wèile shěng qián jiù bù guǎn zhìliàng a! Nǐ juéde ne?",
                "Fixing these things isn’t hard, but how much are you planning to spend? If your budget’s tight, finding your own materials can save you quite a bit. Just don’t sacrifice quality to save money! What do you think?")
        case "repairAsk":
            return JadeLine(
                "我想尽量省钱，能修就修。",
                "Wǒ xiǎng jǐnliàng shěng qián, néng xiū jiù xiū.",
                "I’d like to save as much as I can. Let’s fix what we can.")
        case "newAsk":
            return JadeLine(
                "我宁愿买新的，质量比较重要。",
                "Wǒ nìngyuàn mǎi xīn de, zhìliàng bǐjiào zhòngyào.",
                "I’d rather buy new furniture. Quality matters more to me.")
        case "workAsk":
            return JadeLine(
                "我可以帮你干活来换家具吗？",
                "Wǒ kěyǐ bāng nǐ gànhuó lái huàn jiājù ma?",
                "Could I do some work for you in exchange for furniture?")
        case "repair":
            return JadeLine(
                "那就先修旧椅子吧。自己准备材料能节省不少钱。去小屋的院子里捡三根木棍，再付我二十枚金币就行了。",
                "Nà jiù xiān xiū jiù yǐzi ba. Zìjǐ zhǔnbèi cáiliào néng jiéshěng bù shǎo qián. Qù xiǎowū de yuànzi lǐ jiǎn sān gēn mùgùn, zài fù wǒ èrshí méi jīnbì jiù xíng le.",
                "Let’s fix the old chair first. Supplying your own materials saves quite a bit. Pick up three wooden sticks in the cottage yard and pay me 20 gold. That’s all I need.")
        case "new":
            return JadeLine(
                "这把新椅子很结实，六十枚金币就能买下，不用你准备材料。",
                "Zhè bǎ xīn yǐzi hěn jiēshi, liùshí méi jīnbì jiù néng mǎixià, bú yòng nǐ zhǔnbèi cáiliào.",
                "This new chair is sturdy. It’s yours for 60 gold, no materials needed.")
        case "work":
            return JadeLine(
                "正好，我缺点儿木料。你去小屋的院子里帮我捡五根木棍，我就给你一把椅子，不收钱。",
                "Zhènghǎo, wǒ quē diǎnr mùliào. Nǐ qù xiǎowū de yuànzi lǐ bāng wǒ jiǎn wǔ gēn mùgùn, wǒ jiù gěi nǐ yì bǎ yǐzi, bù shōu qián.",
                "Perfect timing. I’m short on wood. Gather five wooden sticks for me in the cottage yard and I’ll give you a chair at no charge.")
        case "deliverAsk":
            return JadeLine(
                "您要的木棍我带来了，给您。",
                "Nín yào de mùgùn wǒ dài lái le, gěi nín.",
                "I brought the sticks you asked for. Here you go.")
        case "payAsk":
            return JadeLine(
                "这把新椅子我要了。给您六十枚金币。",
                "Zhè bǎ xīn yǐzi wǒ yào le. Gěi nín liùshí méi jīnbì.",
                "I’ll take the new chair. Here’s 60 gold.")
        case "bambooAsk":
            return JadeLine(
                "我有些竹子，能用竹子代替木棍吗？",
                "Wǒ yǒu xiē zhúzi, néng yòng zhúzi dàitì mùgùn ma?",
                "I have some bamboo. Could I use that instead of wooden sticks?")
        case "bamboo":
            return JadeLine(
                "竹子也能做家具，不过这回我得用实心的木棍。你去小屋的院子里找找吧。",
                "Zhúzi yě néng zuò jiājù, búguò zhè huí wǒ děi yòng shíxīn de mùgùn. Nǐ qù xiǎowū de yuànzi lǐ zhǎozhao ba.",
                "You can make furniture out of bamboo too, but this time I need solid wooden sticks. Try looking in the cottage yard.")
        case "short":
            return JadeLine(
                "木棍还不够。回小屋的院子里再找找吧。",
                "Mùgùn hái bú gòu. Huí xiǎowū de yuànzi lǐ zài zhǎozhao ba.",
                "That’s not quite enough sticks. Have another look in the cottage yard.")
        case "poor":
            return JadeLine(
                "金币不够也没关系。要不，你帮我干点儿活，换把椅子？",
                "Jīnbì bú gòu yě méi guānxi. Yàobù, nǐ bāng wǒ gàn diǎnr huó, huàn bǎ yǐzi?",
                "It’s all right if you’re short on gold. How about doing some work for me in exchange for a chair?")
        case "ready":
            return JadeLine(
                "来，椅子给你。你要是想在院子里种菜，就去找王梅，她那儿有种子。",
                "Lái, yǐzi gěi nǐ. Nǐ yàoshi xiǎng zài yuànzi lǐ zhòng cài, jiù qù zhǎo Wáng Méi, tā nàr yǒu zhǒngzi.",
                "Here’s your chair. If you’d like to grow vegetables in your yard, go see Wang Mei. She has seeds.")
        case "meiAsk":
            return JadeLine(
                "王梅，我想学着种菜。你能教教我怎么开始吗？",
                "Wáng Méi, wǒ xiǎng xuézhe zhòng cài. Nǐ néng jiāojiao wǒ zěnme kāishǐ ma?",
                "Wang Mei, I’d like to learn to grow vegetables. Could you show me how to get started?")
        case "mei":
            return JadeLine(
                "既然你有自己的院子，不如种点儿东西。这样既能省钱，又能赚一点儿收入。这些种子送给你。种植蔬菜要选土壤肥沃的地方。以后你可以来我这儿买种子，也可以把种的菜卖给我。对了，别忘了把椅子摆在小屋里！",
                "Jìrán nǐ yǒu zìjǐ de yuànzi, bùrú zhòng diǎnr dōngxi. Zhèyàng jì néng shěng qián, yòu néng zhuàn yìdiǎnr shōurù. Zhèxiē zhǒngzi sòng gěi nǐ. Zhòngzhí shūcài yào xuǎn tǔrǎng féiwò de dìfang. Yǐhòu nǐ kěyǐ lái wǒ zhèr mǎi zhǒngzi, yě kěyǐ bǎ zhòng de cài mài gěi wǒ. Duì le, bié wàng le bǎ yǐzi bǎi zài xiǎowū lǐ!",
                "Since you have your own yard, why not grow something? You’ll save money and earn a little income too. These seeds are free. Pick a spot with rich soil to plant your vegetables. You can buy more seeds from me and sell me what you grow. Oh, and don’t forget to put your chair in the cottage!")
        case "harvestAsk":
            return JadeLine(
                "王梅，这是我刚收的菜，带来给您尝尝。",
                "Wáng Méi, zhè shì wǒ gāng shōu de cài, dài lái gěi nín chángchang.",
                "Wang Mei, I brought you some vegetables I just harvested. Give them a try!")
        case "gift":
            return JadeLine(
                "哎呀，这菜真新鲜，谢谢你！这盆花送你，放在窗边正好。对了，这本《茶馆小记》在我柜子里放了好几年了。送给你吧，喝茶的时候翻翻！",
                "Āiyā, zhè cài zhēn xīnxiān, xièxie nǐ! Zhè pén huā sòng nǐ, fàng zài chuāngbiān zhènghǎo. Duì le, zhè běn 《Cháguǎn Xiǎojì》 zài wǒ guìzi li fàng le hǎo jǐ nián le. Sòng gěi nǐ ba, hē chá de shíhou fānfān!",
                "Oh, these are so fresh, thank you! This plant’s for you—it’ll look just right by the window. Oh, and I’ve had this copy of Teahouse Notes sitting in my cupboard for years. It’s yours to leaf through over tea!")
        case "done":
            return JadeLine(
                "总算安顿下来了！获得一百枚金币、一百点经验、盆栽和《茶馆小记》。",
                "Zǒngsuàn āndùn xiàlai le! Huòdé yì bǎi méi jīnbì, yì bǎi diǎn jīngyàn, pénzāi hé 《Cháguǎn Xiǎojì》.",
                "Settled in at last! You earned 100 gold, 100 XP, a potted plant and Teahouse Notes.")
        default:
            return JadeLine()
        }
    }
}
