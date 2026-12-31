// Shared by the editor and the game; no network or app bundle dependencies.
nonisolated enum JadeLexicon {
    private static let words: [String: String] = {
        var result: [String: String] = [:]
        for entry in glossary.split(whereSeparator: { $0 == "|" || $0 == "\n" }) {
            let fields = entry.split(separator: ":", maxSplits: 1)
            precondition(fields.count == 2 && result[String(fields[0])] == nil, "Invalid glossary entry: \(entry)")
            result[String(fields[0])] = String(fields[1])
        }
        for entry in (questGlossary + "\n" + compounds).split(whereSeparator: { $0 == "|" || $0 == "\n" }) {
            let fields = entry.split(separator: ":", maxSplits: 1)
            let word = String(fields[0])
            if result[word] == nil { result[word] = String(fields[1]) }
        }
        // Group spoken prices, ages and measurements, but not the following unit.
        let digits = ["", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
        for number in 11...99 {
            let tens = number < 20 ? "" : digits[number / 10]
            result[tens + "十" + digits[number % 10]] = String(number)
        }
        for n in 1...9 { result[digits[n] + "百"] = String(n * 100) }
        result["两百"] = "200"
        return result
    }()
    private static let longest = words.keys.map(\.count).max() ?? 1

    static func definition(_ word: String) -> String? { words[word] }

    // Lexical units from the spoken dialogue, not arbitrary sequences of adjacent
    // Han characters. Productive combinations like 三 / 根 / 木棍 stay separate.
    private static let compounds = """
    手艺人:artisan; craftsperson
    说说话:to chat|第一:first|第二:second|第三:third|第几:which number in a sequence|还有:there is also; furthermore|这话:these words; this remark|朝南:facing south|店里:in the shop|下锅:to put into the pot|铺开:to spread out|铺平:to lay flat|洒水:to sprinkle water|压弯:to bend under pressure|长成:to grow into|远门:long trip|家家:every household|头一天:first day|头一回:first time|地边:edge of a field|有事:to have something to do
    搭把手:to lend a hand|大料:large stock timber; star anise|左手:left hand|右手:right hand|脚步:footsteps|口气:tone of voice; breath|内裤:underwear|姑娘家:young woman|来客:visitor|花猫:tabby cat|远门:long trip|这下:now; this time|开店:to open a shop|开药:to prescribe medicine|发财:to make a fortune|硬是:insistently; simply|专管:to be in charge of|满满:completely full
    调匀:to mix evenly|加宽:to widen|等不了:cannot wait|急着:to be eager to|忙着:to be busy doing|吓着:to frighten|轮着:to take turns|说好:to agree on|说错:to misspeak|听成:to hear as|做成:to make into; to accomplish|换成:to change into|拍下:to capture in a photo|碰坏:to damage by knocking|移开:to move aside|长成:to grow into|喝完:to finish drinking|细看:to examine closely|往回:back; in reverse|朝着:towards|赶早:to set out early|有事:to have something to do|地上:on the ground|墙上:on the wall|窗外:outside the window|地里:in the field|屋里:indoors|手上:on hand
    桌底:underside of a table|桌凳:tables and stools|筐底:bottom of a basket|暖雨:warm rain|浅印:faint mark|叮叮:ding-ding|教教:to give a little instruction|管管:to take care of; to discipline|能不能:whether one can|够不够:whether it is enough|好不好:whether it is good; OK?
    进行:to carry out; to proceed|公告:public notice|以来:since|也好:also good; might as well|生词本:vocabulary notebook|种薯:seed potato|木凳:wooden stool|榆木桌:elm table|韭菜种子:leek seeds|白菜种子:cabbage seeds|胡萝卜种子:carrot seeds
    搬进来:to move in here|搬进去:to move in there|记下来:to write down|看上去:to appear; to look|看出来:to make out; to discern|看得出来:to be able to tell|拿出来:to take out|长出来:to sprout; to grow out
    手艺:craft; craftsmanship; skill|熟能生巧:practice makes perfect|学徒:apprentice|眼力:eyesight; discernment|工钱:wages; labour cost|人工:labour; artificial|材料费:material costs|安装费:installation fee|耐用:durable|重做:to redo|重来:to start over|收工:to finish work|收尾:to finish up|交货:to deliver goods|现成:ready-made|搭档:partner
    书柜:bookcase|地板:floor; floorboards|木地板:wooden flooring|楼上:upstairs|楼下:downstairs|屋檐:eaves|屋顶:roof|墙角:corner of a wall|地砖:floor tile|地毯:carpet|窗框:window frame|窗缝:window gap|漏风:to let in a draft|门牌:doorplate; house number|密封条:sealing strip|排水沟:drainage ditch|过道:passage; aisle|朝向:orientation; to face|拱门:archway
    竹条:bamboo strip|木条:wooden strip|木块:block of wood|板子:board; plank|架子:rack; frame|搁板:shelf|滑轨:sliding rail|榫头:tenon|钉子:nail|绳子:rope; string|板凳:bench; stool|长凳:bench|长桌:long table|方桌:square table|圆桌:round table|茶几:tea table|台灯:desk lamp|灯泡:light bulb|电路:electric circuit|水表:water meter|把手:handle|抓痕:scratch marks|印子:mark; imprint|表面:surface; appearance
    床头:head of a bed|床脚:foot of a bed|床边:bedside|床头柜:bedside table|双人床:double bed|椅架:chair frame|椅腿:chair leg|椅面:chair seat|椅垫:chair cushion|坐垫:seat cushion|软垫:pad; cushion|垫子:mat; cushion|扶手椅:armchair|帘子:curtain|扇子:fan|柜台:counter|座位:seat|位子:seat; position|花盆:flowerpot|花瓶:vase|石板:stone slab|石槽:stone trough
    合租:to share a rental|短租:short-term rental|长租:long-term rental|临街:facing the street|搬进:to move into|搬走:to move away|长住:to stay long-term|共用:to share; shared|家里:at home; family|院里:in the yard|后院:backyard|小院:small courtyard|家门口:doorstep|老屋:old house|老式:old-fashioned|楼房:multi-storey building|门卫:doorkeeper; security guard|水费:water bill|网费:internet bill|宽带:broadband|经理:manager|对账:to reconcile accounts|进价:purchase cost|数量:quantity|上限:upper limit|售罄:sold out|收钱:to collect payment|花钱:to spend money|费钱:costly|省事:to save trouble|省心:to save worry
    茶汤:brewed tea|茶香:tea aroma|浓茶:strong tea|热茶:hot tea|清茶:plain tea|茉莉花茶:jasmine tea|龙井茶:Longjing tea|咖啡馆:café|咖啡机:coffee maker|面包师:baker|面包店:bakery|面包:bread|清汤面:noodles in clear broth|汤面:noodle soup|生煎:pan-fried buns|虾仁:peeled shrimp|苦味:bitter taste|菜名:dish name|菜叶:vegetable leaf|菜根:vegetable root|菜地:vegetable plot|菜场:produce market|菜市场:produce market|青菜:leafy greens|白菜:Chinese cabbage|土豆:potato|韭菜:Chinese leek|香菜:cilantro|春笋:spring bamboo shoot|桃子:peach|饭盒:lunch box|篮子:basket|罐子:jar; can|盘子:plate|纸袋:paper bag|出锅:to finish cooking|蹭饭:to get a free meal
    山路:mountain path|山腰:mountainside|山上:on the mountain|山里:in the mountains|上山:to go up a mountain|下山:to go down a mountain|大路:main road|小路:path; trail|河边:riverside|溪水:stream water|桥头:end of a bridge|桥边:beside a bridge|小桥:small bridge|码头:wharf; pier|竹排:bamboo raft|林子:woods|竹梢:bamboo tip|树尖:treetop|树节:knot in wood|松树:pine tree|桃树:peach tree|树枝:branch|石头:stone|泥土:soil; earth|气候:climate|成熟:ripe; mature|露水:dew|南风:south wind|大雨:heavy rain|下雨天:rainy day|大热天:very hot day|温水:warm water|干雪:dry snow|湿雪:wet snow|发黄:to turn yellow
    街坊:neighbour|老街:old street|街头:street corner; street|街尾:end of the street|街边:roadside|拐角:corner|镇上:in town|东边:east side|两边:both sides|边上:beside; edge|身后:behind someone|脚下:underfoot|沿着:along|笔直:straight|顺路:on the way|带来:to bring|拿来:to bring here|上车:to board a vehicle|骑车:to ride a bicycle|班车:scheduled bus|末班车:last bus|早班车:early bus|退票:to return a ticket|送货:to deliver goods|快递员:courier|车声:sound of traffic|脚步声:footsteps
    收音机:radio|二胡:erhu; two-stringed fiddle|越剧:Yue opera|唱词:lyrics; libretto|曲子:tune; melody|铃声:ringing sound|耳塞:earplugs|呼噜:snoring|打牌:to play cards|洗牌:to shuffle cards|手电:flashlight|肥皂:soap|洗衣粉:laundry detergent|胶鞋:rubber shoes|梳子:comb|短发:short hair|画册:picture album|纸片:slip of paper|工作室:studio|功能:function; feature|头像:profile picture; portrait|记号:mark; sign|编号:serial number; to number
    书签:bookmark|背包:backpack|公告栏:notice board|物品:item; article|收藏:to collect; to bookmark|购买:to buy; to purchase|买入:to buy|出售:to sell|取消:to cancel|关闭:to close|确认:to confirm|翻译:to translate; translation|查看:to examine; to view|词语:word; expression|点击:to click|按住:to hold down|玩家:player|交谈:to converse|移动:to move|红灯笼:red lantern|生长:to grow
    大姐:older sister; respectful address for a woman|老周:Old Zhou; familiar address for Zhou|咱俩:the two of us|你俩:you two|年轻人:young person|陌生人:stranger|老朋友:old friend|自家:one's own family|娘家:married woman's parental home|养家:to support a family|家常:everyday family matters|家长:parent; guardian|面生:unfamiliar-looking|耳熟:familiar-sounding|面子:face; reputation|要面子:to care about one's image|丢人:embarrassing; to lose face|相亲:to go on a blind date|招呼:greeting; to greet|顶嘴:to talk back|别扭:awkward; uncomfortable|发愁:to worry|心急:impatient; anxious|想家:to miss home|怪不得:no wonder|难怪:no wonder|着想:to consider someone's interests|信不过:to distrust|扯平:to be even|当面:face to face|做主:to make the decision|作证:to testify|在场:present; on the scene|公平:fair; impartial
    上次:last time|下次:next time|这次:this time|每次:each time|上回:last time|下回:next time|上周:last week|下周:next week|上个月:last month|下个月:next month|月底:end of the month|每月:every month|半年:half a year|夜班:night shift|那会儿:at that time|有时候:sometimes|多久:how long|早就:long ago; already|转眼:in an instant|一点点:a tiny bit|点儿:a little|有点儿:a little|有些:some; somewhat|好几:quite a few|什么样:what kind|哪样:which kind|别的:other|剩下:to remain; left over|整个:whole; entire|整整:exactly; a full|多半:most; probably|八成:eighty percent; probably|半边:one side; half|个头:height; size|人数:number of people|天数:number of days|岁数:age|劲儿:strength; energy
    宁可:would rather|非得:to have to; must|免得:so as to avoid|只顾:to focus only on|不准:not allowed; inaccurate|要不要:whether to; do you want to|是不是:whether; is it so|有没有:whether there is; do you have|当心:to be careful|干吗:why; to do what|少不了:cannot do without|一心:wholeheartedly|正经:serious; proper|显眼:conspicuous|过瘾:gratifying; satisfying|清静:peaceful; quiet|照旧:as before|好玩:fun|好用:easy to use|长大:to grow up|醒来:to wake up|睡着:to fall asleep|找到:to find|碰上:to encounter|看出:to discern|看来:it seems|记下:to note down|看上:to take a liking to|吵醒:to wake by making noise|赶不上:to miss; to be unable to catch up|来得及:to have enough time|迷上:to become fascinated by|透气:to breathe; ventilated|打发:to send away; to pass time|打通:to get through; to open up|坐下:to sit down|放下:to put down|卡住:to get stuck|直说:to speak frankly|光顾:to patronize; to visit|借给:to lend to|留给:to leave for|送给:to give to|进出:to enter and exit|进门:to enter|出远门:to go on a long trip
    听听:to listen briefly|尝尝:to taste; to try|坐坐:to sit for a while|歇歇:to rest a little|找找:to look around for|聊聊:to have a chat|说说:to talk a little|走走:to take a walk|问问:to ask around|查查:to check|闻闻:to smell|算算:to calculate|挑挑:to pick out|摇摇:to shake|换换:to change things up|摸摸:to feel; to touch|量量:to measure
    """

    // Give the word's independent senses here. Sentence translations belong
    // to JadeLine. Keep quantities and classifiers separate from their nouns.
    private static let questGlossary = """
    收藏品:collectible|书籍:books|书架:bookshelf|小记:short notes; sketches|柜子:cabinet; cupboard|翻翻:to leaf through|书:book|本:volume; measure word for books|桂花:osmanthus flowers|浇水:to water|原因:reason; cause|结果:result; outcome|湿:wet; damp|昨晚:last night|倒:to fall over|说出:to say; to express|肚子:belly; stomach|时候:time; moment|好几:quite a few|屋里:indoors; inside the room|坐下:to sit down|往:toward|左:left|以为:to think; to assume|加:to add|正好:just right|后:after; behind
    沿:along; to follow|南边:south; southern side|小路:path; trail|踩:to step on|响:to make a sound; loud|确认:to confirm|路牌:road sign
    活:work; job|继续:to continue
    既然:since; given that|既:both; as well as|摆:to put; to arrange|请教:to ask for advice|交:to hand over; to submit|修好:to fix|六十:sixty|二十:twenty|一百:one hundred
    裂开:to split open|缺:to lack; to be short of|道:path; way; measure word for lines|捡起:to pick up|摆放:to place; to arrange|要不:otherwise; or else|有点:a little|卖给:to sell to
    安顿:to settle; to arrange|损坏:to damage; to be damaged|修理:to repair; to mend|预算:budget; to budget|节省:to save; to economize|种植:to plant; to cultivate
    任务:task; mission; quest|主线:main thread; main storyline|完成:to complete; to finish|进行中:in progress|进度:progress|奖励:reward; to reward|盆栽:potted plant|解锁:to unlock|园艺:gardening; horticulture|交易:trade; transaction|生词:new word|对话:dialogue; conversation|前往:to go to; to head for|返回:to return|已:already
    小屋:small house; cottage|旧屋:old house|空:empty; vacant|长满:to be overgrown with|草:grass|房主:homeowner|很久:a long time|情况:situation; condition; circumstances|处:place; location|付给:to pay to|新:new|劳动:labour; to work|捡:to pick up|木棍:wooden stick|交给:to hand over to|摆好:to put in place|耕地:farmland; to till land|播种:to sow
    桌面:tabletop; desktop|墙壁:wall|床板:bed board; bed slat|裂:to split; to crack|缝:crack; gap; seam|洞:hole; cave|没法:to have no way to|换掉:to replace|有限:limited|不管:regardless of; to ignore|省钱:to save money|尽量:as much as possible|宁愿:would rather|干活:to work|结实:sturdy; strong|准备:to prepare; preparation|木料:timber; lumber|代替:to replace; to substitute for|实心:solid; not hollow|不少:quite a few|种菜:to grow vegetables|蔬菜:vegetables|肥沃:fertile|总算:finally; at last|获得:to obtain; to gain|窗边:window side|茶馆老板:tea house owner|物业经理:property manager
    """

    static func segments(_ chinese: String) -> [(text: String, english: String?)] {
        let chars = Array(chinese)
        // Optimize the whole line: cover as many characters as possible, then
        // prefer fewer words. A greedy prefix can strand half of the next word.
        var best = Array(repeating: (unknown: 0, cost: 0, end: 0), count: chars.count + 1)
        for i in chars.indices.reversed() {
            let next = best[i + 1]
            best[i] = (next.unknown + 1, next.cost + 1, i + 1)
            for end in (i + 1)...min(chars.count, i + longest) {
                let word = String(chars[i..<end])
                guard words[word] != nil else { continue }
                let suffix = best[end]
                // Keep noun suffixes attached: 租 / 房子, not 租房 / 子.
                // A free verb can overlap the next noun (搬 / 家具, not 搬家 / 具).
                if end < chars.count {
                    let next = chars[end]
                    if word == "搬家" && next == "具" { continue }
                    if word == "一下" && (next == "午" || next == "锅") { continue }
                }
                let cost = suffix.cost + (word == "子" || word == "儿" ? 2 : 1)
                if (suffix.unknown, cost) <= (best[i].unknown, best[i].cost) {
                    best[i] = (suffix.unknown, cost, end)
                }
            }
        }
        var result: [(text: String, english: String?)] = []
        var start = 0
        while start < chars.count {
            let end = best[start].end
            let text = String(chars[start..<end])
            result.append((text, words[text]))
            start = end
        }
        return result
    }

    // Dialogue vocabulary checked against Resources/hsk-vocabulary.json (which
    // has no English), plus VillageVocabulary terms and Anji-specific glosses.
    private static let glossary = """
    歉:apology|热水澡:hot bath or shower|热水:hot water|打呼噜:snore|电锯:power saw|石阶:stone steps|水位:water level
    省得:so as to avoid|会儿:a moment|转转:look around|认准:identify clearly|撑伞:hold up an umbrella
    竹篮:bamboo basket|竹筐:bamboo basket|竹椅:bamboo chair|茶园:tea plantation|茶山:tea-growing hills|茶水:tea|茶桌:tea table|茶店:tea shop
    农民:farmer|农场:farm|田地:farmland|种菜:to grow vegetables|蔬菜:vegetables|胡萝卜:carrot|西红柿:tomato|种植:to plant; to cultivate
    商人:merchant|店主:shop owner|木材:timber|榆木:elm wood|木椅:wooden chair|椅背:chair back|桌腿:table leg|木桌:wooden table
    木门:wooden door
    早晨:morning|再会:see you again|没错:that's right|小心:be careful|抱歉:sorry|打扰:disturb|请进:please come in
    元:yuan|零:zero|千:thousand|万:ten thousand|日:day; sun|西:west|北:north|冷:cold|美:beautiful|房:house; room
    明:bright; next|安:peaceful
    电脑:computer|游戏:game|世界:world|快乐:happy|拼音:pinyin|英文:English|英语:English language|语言:language|中国菜:Chinese food
    米饭:cooked rice|面条:noodles|饺子:dumplings|牛奶:milk|牛肉:beef|猪肉:pork|鸡肉:chicken|香蕉:banana|餐厅:restaurant|饭店:restaurant; hotel
    小朋友:child|小孩:child|小猫:kitten|小狗:puppy|狗:dog|马:horse|牛:cow|鸡:chicken|羊:sheep; goat|跑步:run|读:read
    听懂:understand by listening
    你好:hello|您好:hello (polite)|大家好:hello everyone|再见:goodbye|谢谢:thank you|多谢:many thanks|不客气:you're welcome
    对不起:sorry|没关系:that's all right|好久不见:long time no see|欢迎:welcome|请问:may I ask|没事:it's OK|早安:good morning
    晚安:good night
    中国:China|中国人:Chinese person|中文:Chinese language|汉语:Mandarin Chinese|汉字:Chinese character|普通话:Mandarin
    学习:study; learn|学生:student|老师:teacher|学校:school|大学:university|北京:Beijing|上海:Shanghai|名字:name|叫做:be called
    明天:tomorrow|昨天:yesterday|今天:today|每天:every day|天天:every day|今年:this year|明年:next year|去年:last year
    昨晚:last night|今晚:tonight|明早:tomorrow morning
    早上:morning|上午:morning|中午:noon|下午:afternoon|晚上:evening|半夜:midnight|傍晚:dusk|小时:hour|分钟:minute|钟头:hour
    时候:time; when|时间:time|周末:weekend|星期:week|春天:spring|夏天:summer|秋天:autumn|冬天:winter|天气:weather|下雨:rain|下雪:snow
    太阳:sun|阳光:sunshine|空气:air
    什么:what|为什么:why|怎么:how; why|怎么样:how about; how is it|怎么办:what to do|哪里:where|哪儿:where|哪些:which ones
    多少:how much; how many|几个:how many; a few|这个:this one|那个:that one|这些:these|那些:those|这里:here|那里:there|这儿:here
    那儿:there|这边:this side|那边:that side|这么:so; this much|那么:so; that much|这样:like this|那样:like that
    我们:we; us|你们:you (plural)|他们:they; them|她们:they (female)|它们:they (things)|咱们:we (including you)|大家:everyone
    自己:oneself|别人:other people|人家:other people; household|朋友:friend|同学:classmate|先生:Mr.; gentleman|小姐:Miss|孩子:child
    儿子:son|女儿:daughter|父母:parents|爸爸:dad|妈妈:mom|哥哥:older brother|姐姐:older sister|弟弟:younger brother
    妹妹:younger sister|阿姨:auntie|爷爷:grandpa|奶奶:grandma|家人:family|老人:elderly person|姑娘:young woman|闺女:daughter
    一下:briefly; a bit|一点儿:a little|一点:a little; one o'clock|一些:some|一半:half|一会儿:a moment|一会:a moment|一起:together
    一块儿:together|一共:in total|一样:same|一直:all along; straight ahead|一般:usually; ordinary|一边:one side; while
    一路:all the way|一辈子:a lifetime|一阵:a spell; a burst|头一回:first time|第一次:first time
    不要:don't; not want|不错:pretty good|不用:no need|不仅:not only|不够:not enough|不如:not as good as; how about
    不过:however; only|不然:otherwise|不行:won't do|没有:not have; haven't|可以:can; may|可能:possible; perhaps|应该:should
    需要:need|愿意:willing|想要:want|喜欢:like|希望:hope|觉得:feel; think|以为:assume|知道:know|认识:know; recognize|认得:recognize
    了解:to understand; to learn about|明白:to understand; clear|记得:to remember|忘记:to forget|习惯:habit; to be accustomed to|打算:to plan; intention|担心:to worry|放心:to feel at ease|同意:to agree|相信:to believe
    但是:but|可是:but|因为:because|所以:therefore|或者:or|还是:still; or|虽然:although|而且:moreover|如果:if|要是:if|万一:in case
    只要:as long as|只有:only; only if|只是:just; only|为了:in order to|由于:due to|即使:even if|就算:even if|除了:except; besides
    另外:in addition|然后:then|其实:actually|就是:exactly; just|反正:anyway|毕竟:after all|倒是:actually; on the other hand
    当然:of course|肯定:definitely|也许:perhaps|恐怕:I'm afraid; probably|说不定:maybe
    平时:usually|常常:often|经常:frequently|有时:sometimes|总是:always|已经:already|正在:currently|刚才:just now|现在:now|最近:recently
    以前:before|以后:after; later|之前:before|之间:between|后来:later|最后:finally|原来:originally; it turns out|本来:originally
    当初:at first|小时候:in childhood|从小:since childhood|半天:half a day; ages|暂时:temporarily|突然:suddenly|马上:right away
    终于:finally
    最好:best; had better|特别:especially; special|非常:very|尤其:especially|真是:really|正好:just right|好像:seem|好久:a long time
    明明:clearly; obviously|直接:directly|赶紧:hurry up|慢慢:slowly|随便:as you like; casually|顺便:while you're at it
    特意:on purpose|干脆:simply; might as well|格外:especially|重新:again; anew|互相:each other|顺着:along; following
    随着:along with|越来越:more and more|差不多:almost; about the same
    好吃:delicious|好听:pleasant to hear|好看:good-looking|好笑:funny|有意思:interesting|意思:meaning|便宜:inexpensive|新鲜:fresh
    年轻:young|舒服:comfortable|容易:easy|清楚:clear|安静:quiet|方便:convenient|干净:clean|宽敞:spacious|明亮:bright|合适:suitable
    满意:satisfied|安全:safe|拥挤:crowded|认真:serious; conscientious|奇怪:strange|热闹:lively|暖和:warm|紧张:nervous; tight
    细心:careful|厉害:impressive; severe|可惜:what a pity|高兴:happy|开心:happy|生气:angry|失望:disappointed
    难得:rare; hard to come by|陌生:unfamiliar|明显:obvious|重要:important|漂亮:beautiful
    进来:come in|进去:go in|出来:come out|出去:go out|出门:go out|回去:go back|回来:come back|回家:go home|过来:come over
    过去:go over; the past|起来:rise; start to|上去:go up|上来:come up|下来:come down|下去:go down|回头:turn around; later
    离开:leave|路上:on the way|旁边:beside|左边:left side|右边:right side|前面:in front|后面:behind|外面:outside|里面:inside|上面:above
    下面:below|对面:opposite|中间:middle|底下:underneath|身边:by one's side|附近:nearby|隔壁:next door|路边:roadside|门口:doorway
    方向:direction|地方:place|位置:position|地图:map
    见面:meet|看见:see|听见:hear|听说:hear that|说话:speak|聊天:chat|介绍:introduce|帮忙:help|麻烦:trouble; bother|关心:care about
    关系:relationship|发现:discover|开始:begin|收到:receive|得到:obtain|遇到:encounter|碰见:run into|打听:ask around|告诉:tell
    问题:question; problem|办法:method; solution|主意:idea|建议:suggestion|安排:arrange|回答:answer|提醒:remind|答应:agree; promise
    客气:polite|称呼:address; call|打招呼:greet|点头:nod|抬头:raise one's head|低头:lower one's head|吵架:quarrel|试试:give it a try
    看看:take a look|等等:wait a moment; etc.
    工作:work|上班:go to work|下班:finish work|休息:rest|睡觉:sleep|起床:get up|散步:take a walk|开会:have a meeting
    办公:work in an office|办公室:office|老板:boss; proprietor|师傅:master craftsman|徒弟:apprentice|助理:assistant|工资:wages
    收入:income|利润:profit|成本:cost|优惠:discount|零钱:change|金币:gold coin|买卖:business; trade|生意:business|市场:market
    客人:guest; customer|顾客:customer|游客:tourist|商场:shopping mall|商店:shop|药店:pharmacy|快递:express delivery|排队:line up
    停车:park a vehicle|车站:station|公路:highway|自行车:bicycle|出差:business trip|过年:celebrate the New Year
    房东:landlord|房客:tenant|邻居:neighbor|中介:agent; agency|室友:roommate|客厅:living room|卧室:bedroom|厨房:kitchen
    卫生间:bathroom|阳台:balcony|书房:study|走廊:hallway|家具:furniture|沙发:sofa|衣柜:wardrobe|书桌:desk|椅子:chair|餐桌:dining table
    窗帘:curtains|冰箱:fridge|空调:air conditioner|洗衣机:washing machine|电视:television|热水器:water heater|微波炉:microwave
    小区:residential community|楼层:floor; storey|面积:area; size|地址:address|环境:surroundings; environment
    周围:around; nearby|交通:transport|电梯:elevator|租房:rent a home|出租:rent out|搬家:move house|看房:view a home|联系:contact
    选择:choose; choice|参观:tour; look around|入住:move in|退租:end a lease|房租:rent|押金:deposit|合同:contract|费用:fees; costs
    付款:pay|签字:sign|水电费:water and electricity bills|租期:lease term|价格:price|商量:discuss; negotiate
    比较:to compare; relatively|决定:to decide; decision|维修:to maintain; to repair|打扫:to clean; to sweep|检查:to check; to inspect; inspection|负责:to be responsible for
    房子:house; building|房间:room|屋子:room; house|公寓:apartment|院子:yard; courtyard|花园:garden|楼梯:stairs|钥匙:key|窗户:window|桌子:table
    柜子:cabinet|箱子:box|被子:quilt|牌子:sign; brand|灯笼:lantern|袋子:bag|东西:thing; stuff|物业:property management|装修:renovate
    装饰:decorate|租金:rent|贷款:loan|到期:expire|水电:water and electricity|漏水:leak water|安装:install
    早饭:breakfast|午饭:lunch|晚饭:dinner|吃饭:eat a meal|喝茶:drink tea|咖啡:coffee|包子:steamed stuffed bun|菜包:vegetable bun
    肉包:meat bun|面包:bread|鸡蛋:egg|水果:fruit|苹果:apple|西瓜:watermelon|黄瓜:cucumber|辣椒:chili pepper|橘子:mandarin orange
    茶叶:tea leaves|绿茶:green tea|白茶:white tea|红茶:black tea|茶馆:teahouse|茶楼:teahouse|茶壶:teapot|茶杯:teacup|泡茶:brew tea
    开水:boiled water|杯子:cup|筷子:chopsticks|点心:snack|味道:flavor; smell|好喝:tasty (drink)|趁热:while hot
    安吉:Anji|杭州:Hangzhou|王梅:Wang Mei|陈伯:Uncle Chen|林小雨:Lin Xiaoyu|小雨:Xiaoyu; light rain|周建国:Zhou Jianguo|李明:Li Ming
    村子:village|村口:village entrance|村里:in the village|菜园:vegetable garden|竹林:bamboo grove|竹子:bamboo|竹笋:bamboo shoot
    种子:seed|叶子:leaf|土壤:soil|开花:bloom|浇水:water plants|收获:harvest|木工:woodworking; carpenter|木匠:carpenter|木头:wood
    木板:plank|凳子:stool|尺子:ruler|尺寸:dimensions|厘米:centimeter|毫米:millimeter|厚度:thickness|材料:material|质量:quality
    颜色:color|风景:scenery
    手机:mobile phone|电话:telephone|相机:camera|拍照:take a photo|照片:photo|摄影:photography|电影:movie|录音:audio recording
    语音:voice; speech|声音:sound; voice|消息:news; message|通知:notify; notice|广告:advertisement|宣传:publicity|记录:record
    日历:calendar|日期:date|手表:watch|衣服:clothes|眼睛:eyes|眼泪:tears|肩膀:shoulder|肚子:belly|感冒:catch a cold|大夫:doctor
    计划:plan|经验:experience|积累:accumulate|结果:result|推荐:recommend|适合:suit|留下:leave behind; stay|接着:then; continue
    接受:accept|收拾:tidy up; pack|放松:relax|放学:finish school|赶上:catch up|来得及:have time|有空:have spare time|来不及:too late
    在意:mind; care about|心疼:feel bad for|怀念:miss; remember fondly|舍不得:be reluctant to part with
    舍得:be willing to give up|受不了:cannot stand|勉强:barely; reluctantly|讲究:pay attention to|样子:appearance; manner
    话题:topic|道理:reason; principle|简历:résumé|面试:job interview|辞职:resign|退休:retire|临时:temporary|拐弯:turn a corner
    熟人:acquaintance|确定:confirm; certain|赞成:approve|反对:oppose|必要:necessary|改造:remodel|再说:talk later; besides
    哎呀:oh dear
    我:I; me|了:completion or change particle|的:possessive or descriptive particle|你:you|一:one|就:then; just
    那:that; then|得:must; get; complement marker|还:still; also; return|不:not|也:also|个:general measure word|来:come
    您:you (polite)|能:can; be able to|吗:yes/no question particle|是:be; yes|有:have; there is|都:all; already
    想:want; think; miss|着:ongoing state particle|上:above; go up|这:this
    把:hold; object marker; measure for handled objects|说:say; speak|他:he; him|没:not; have not
    吧:suggestion or uncertainty particle|在:at; be doing|人:person|先:first|看:look; see|啊:exclamation particle
    好:good; OK|给:give; for|多:many; much|点:a bit; o'clock; order|去:go|可:can; indeed; but
    家:home; family; measure for businesses|下:below; go down; next|几:how many; several|别:don't; other
    换:change; exchange|她:she; her|呢:question or emphasis particle|跟:with; follow|问:ask|天:day; sky|坐:sit; ride
    走:walk; leave|两:two|里:inside|拍:take a photo; pat|找:to look for; to seek|条:measure for long things|子:child; noun suffix
    要:want; need; will|算:count; consider|到:arrive; to|菜:vegetable; dish|三:three|做:do; make|听:listen|老:old; always
    留:keep; stay|又:again; also|吃:eat|回:return; time|门:door|水:water|边:side; edge|过:pass; experience particle
    块:piece; yuan|再:again; then|搬:move; carry|行:OK; work; row|只:only; measure for animals|十:ten
    张:sheet; measure for flat things|放:put; release|往:toward|小:small|拿:take; hold|开:open; start; drive|茶:tea
    早:early; morning|对:correct; toward; pair|钱:money|管:manage; care about|会:can; will; meeting|修:repair
    住:live; stay|睡:sleep|刚:just now|连:even; connect|最:most|少:few; little|谁:who|让:let; make|挑:choose; carry
    省:save; province|快:fast; soon|次:time; occurrence|成:become; succeed|长:long; grow|路:road|送:give; deliver|年:year
    帮:help|山:mountain|叫:call; be named|倒:pour; fall; actually|用:use|哪:which|面:side; surface; noodles|真:really; true
    屋:house; room|买:buy|手:hand|地:ground; adverb marker|等:wait; and so on|大:big|头:head; first|出:go out; produce
    棵:measure for plants|带:bring; lead|妈:mom|它:it|窗:window|光:light; only|板:board|种:plant; kind|写:write|喝:drink
    半:half|桌:table|全:all; whole|发:send; issue|句:sentence|太:too; very|花:flower; spend|干:do; dry|车:vehicle|拉:pull
    怕:fear|才:only then; just|根:root; measure for long objects|正:just; right|声:sound; utterance|清:clear
    事:matter; thing|打:hit; make; play|挺:quite; very|响:sound; ring|店:shop|该:should|儿:child; noun suffix|改:change
    香:fragrant|归:belong to|收:collect; receive|靠:lean on; near|木:wood|街:street|枚:measure for coins|床:bed|忙:busy
    加:add|雨:rain|停:stop|嫌:dislike; mind|像:resemble|第:ordinal prefix|直:straight|高:high; tall|租:rent|五:five
    转:turn; walk around|见:see; meet|热:hot|月:month; moon|和:and; with|进:enter|装:install; pack; pretend|树:tree
    竹:bamboo|编:weave; compile|椅:chair|晚:late; evening|每:every|俩:two people|爱:love|整:whole; tidy|四:four
    班:class; shift|敢:dare|聊:chat|招:recruit; trick|锯:saw|周:week; Zhou|当:act as; when|比:compare; than
    记:remember; record|二:two|按:press; according to|完:finish|位:polite measure for people|杯:cup|工:work|纸:paper
    剩:be left over|更:more|替:for; on behalf of|排:line up; row|墙:wall|晒:dry in the sun|弯:bend|掉:drop; lose
    垫:pad; cushion|玩:play|呀:exclamation particle|久:long time|口:mouth; opening|动:move|闻:smell; hear|猫:cat|鞋:shoe
    站:stand; station|借:borrow; lend|表:watch; form|熟:ripe; familiar; cooked|慢:slow|卖:sell|怪:strange; blame|腿:leg
    短:short|贴:stick; paste|饭:meal; rice|够:enough|旧:old; used|照:shine; photograph; according to|挂:hang|六:six
    费:cost; spend|气:air; anger|从:from|坏:bad; broken|壶:pot; kettle|分:minute; divide|远:far
    扇:fan; measure for doors and windows|碰:touch; bump|脚:foot|宽:wide|漆:paint|常:often|哎:hey; sigh
    呗:casual suggestion particle|包:wrap; bag; bun|急:urgent; anxious|碗:bowl|顶:top; support|忘:forget|陪:accompany
    桥:bridge|湿:wet|伞:umbrella|洗:wash|新:new|接:receive; pick up|查:check|顾:look after|请:please; invite
    量:measure; amount|提:carry; mention|争:compete; argue|静:quiet|朝:toward; morning|前:front; before|步:step
    啦:exclamation particle|锅:pot; wok|姐:older sister|平:flat; level|越:the more|总:always; total|眼:eye
    扣:deduct; fasten|交:hand in; pay|磨:grind; polish|白:white; in vain|笋:bamboo shoot|底:bottom|蹭:rub; tag along
    拆:dismantle|心:heart|时:time; when|肥:fertilizer; fat|空:empty; free|电:electricity|夜:night|片:slice; patch|风:wind
    通:connect; through|篮:basket|架:rack; frame|漏:leak; miss|养:raise; keep|楼:building; floor|差:poor; short of
    夹:clip; pick up|巧:skillful; coincidental|亮:bright|生:raw; grow|咱:we; I|汤:soup|嘴:mouth|牌:sign; brand|哼:hum; hmph
    唱:sing|难:difficult|爸:dad|约:arrange; approximately|试:try|凳:stool|叮:ding|段:section; period|趟:trip|近:near
    梅:plum; Mei|缺:lack|数:count; number|八:eight|苦:bitter; hard|添:add|满:full|尝:taste|百:hundred|嘛:explanatory particle
    外:outside|盘:plate|硬:hard|挖:dig|赶:hurry; catch|河:river|九:nine|筐:basket|催:urge|塞:stuff in|蒜:garlic|重:heavy; again
    些:some|檐:eaves|后:after; behind|皂:soap|七:seven|间:room; measure for rooms|雾:fog|散:scatter; loose|松:loose; pine
    沟:ditch|场:place; measure for events|套:set; suite|雪:snow|压:press|推:push|石:stone|级:level|准:accurate; allow
    学:learn|挪:move over|户:household|缝:gap; sew|印:print; mark|浅:shallow; light|谈:discuss|轮:wheel; turn|东:east|抓:grab
    翻:turn over|灯:lamp|关:close; turn off|书:book|歪:crooked|藏:hide|饿:hungry|趁:take advantage of
    道:way; measure for dishes|午:noon|挤:squeeze; crowded|戴:wear|烦:annoyed; bother|耳:ear|退:return; withdraw
    笔:pen; measure for transactions|错:wrong|被:passive marker; quilt|涨:rise|扯:pull|另:another|选:choose|候:wait|歇:rest
    报:report|捞:scoop up|惯:accustomed to|蓝:blue|落:fall; leave behind|低:low|样:kind; appearance|内:inside|裤:pants
    丢:lose|尾:tail|台:platform; measure for machines|机:machine|传:pass on|号:number; date|猜:guess|草:grass
    座:seat; measure for buildings|拼:piece together|折:fold; discount|沉:heavy; sink|躲:hide|炒:stir-fry|虾:shrimp
    价:price|摇:shake|铺:spread; shop|院:courtyard|韭菜:Chinese chives|黑:black|酸:sour|露:dew; reveal
    背:back; carry on the back|身:body|暖:warm|泡:steep; soak|左:left|绕:go around|鱼:fish|咯吱:creak|吓:frighten|南:south
    码:code; size|变:change|桃:peach|青:green; blue|话:words; speech|欠:owe|搭:build; put together|货:goods|剧:drama
    却:yet; however|醒:wake up|村:village|艺:skill; art|土:soil|捏:pinch|浇:water; pour|透:through; thoroughly
    洒:sprinkle; spill|晴:sunny|补:mend; replenish|免:waive; avoid|呼:call out|份:portion; copy|抽屉:drawer|绳:rope
    赔:compensate|列:list; row|宁:rather|付:pay|门槛:threshold|角:corner; angle|钉:nail|细:fine; thin|深:deep|盆:basin; pot
    罐:jar|红:red|紧:tight|框:frame|摸:touch|方:direction; square|咦:huh|嘿:hey|起:rise; start|煎:pan-fry|右:right|插:insert
    梳:comb|辣:spicy|饱:full after eating|道歉:apologize|闷:stuffy; bored|死:die; extremely|撒:scatter|功:effort; skill
    歌:song|衣:clothing|粉:powder; noodles|末:end|票:ticket|经:through; experience|抱:hug; hold|哦:oh|很:very|王:Wang; king
    姨:aunt|夸:praise|非:not; must|愣:be stunned|剥:peel|辆:measure for vehicles|铃:bell|法:method|懂:understand|卫:guard
    室:room|合:fit; combine|乱:messy|劲:strength|剪:cut|脸:face|财:wealth|哟:oh|粥:porridge|温:warm|岁:years of age
    浓:strong; concentrated|味:taste|淡:light; mild|药:medicine|积:accumulate|灰:dust; gray|强:strong|赚:earn
    食材:ingredients|晾:hang out to dry|自:from; self|凉:cool|专:specially|芝麻:sesame|馆:hall; establishment|敲:knock
    名:name; measure for people|字:character|镇:town|棋:board game; chess|赢:win|骑:ride|限:limit|相:mutual; appearance
    亲:close; relative|瞧:look|琢磨:ponder; figure out|毛:hair; one tenth of a yuan|灌:pour; irrigate|葱:scallion
    作:make; act as|证:certificate; proof|守:guard; keep|雕:carve|仁:kernel; kindness|股:share; burst|勺:spoon
    糟蹋:waste; ruin|瘾:craving|柜:cabinet|抖:shake|磕:knock against|盼:hope for|引:lead; attract|坊:workshop|叶:leaf
    姓:surname; be surnamed|陈:Chen|腰:waist|尖:pointed; tip|力:strength|团:group; ball|春:spring|双:pair|胶:glue|井:well
    桶:bucket|切:cut|甜:sweet|黏:sticky|柿子:persimmon|摘:pick|鸟:bird|捉:catch|虫:insect|嗯:mm; yes|领:lead; collect|啄:peck
    袋:bag|梢:tip|断:break|化:melt; change|拱:arch; push up|钻:drill; squeeze into|溪:stream|流:flow|顺:smooth; along
    林:forest; Lin|吹:blow|刮:scrape; blow|胡:recklessly; Hu|曲:tune; bent|净:clean; only|集市:market|碎:broken|盒:box
    运:transport|挨:next to; suffer|顿:measure for meals|骂:scold|台阶:step; stair|霜:frost|凭:rely on|信:believe; letter
    档:grade; stall|徒:on foot; in vain|现:now; on the spot|淹:flood|窄:narrow|劝:advise|唉:sigh|爹:dad|主:main; owner
    音:sound|词:word|教:teach|笨:clumsy; foolish|黄:yellow|施肥:apply fertilizer|层:layer; floor|沿:along|李:Li; plum
    认:recognize|逛:stroll; browse|跑:run|撑:hold up; support|偏:slant; insist on|喊:shout|胃:stomach|疼:hurt
    遍:time through|反:opposite|跳:jump|员:member|具:tool; possess|吵:noisy; argue|软:soft|觉:sleep; feel|贵:expensive
    网:net; internet|痕:mark|共:in total|公:public|实际:actual|账:account; bill|各:each|愿:wish|隔:separate; every other
    减:reduce|洗澡:bathe|耐:withstand|形:shape|帘:curtain|盏:measure for lamps|拐:turn|师:teacher; master
    栋:measure for buildings|临:near; face|离:away from|受:receive; endure|潮:damp|胀:swell|锁:lock|削:peel; shave
    搁:put; leave|画:draw; picture|册:volume|本:measure for books; originally|卡:card; stuck|斜:slanted|翘:warp; stick up
    滑:slippery; slide|轨:track|颗:measure for small round things|螺丝:screw|调:adjust; tune|匀:even|扭:twist|料:material
    节:section; festival|刻:carve; quarter hour|显:appear; show|偷懒:slack off|密封:seal tightly|破:broken|米:rice; meter
    腾:clear space|迷:lost; fascinated|肉:meat|讲:speak; explain|烂:rotten|端:carry; end|伸:stretch|尺:ruler; Chinese foot
    瓦:tile|线:line; thread|槽:groove|暗:dark|向:toward|件:measure for items|划:row; mark|式:style|榫:tenon|预:in advance
    榆:elm|踩:step on
    """
}
