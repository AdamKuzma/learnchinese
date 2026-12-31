//
//  VocabularyThemes.swift
//  LearnChinese
//
//  Hand-sorted themes for saved vocabulary. Concrete words live in real-life
//  scenes; abstract words are grouped by what they express. Each word belongs
//  to one theme, listed in study order so near-synonyms sit side by side.
//

import Foundation

nonisolated enum VocabularyThemeKind: String, CaseIterable, Sendable {
    case scene
    case idea

    var title: String {
        switch self {
        case .scene: return "Real-life scenes"
        case .idea: return "Ideas & word types"
        }
    }
}

nonisolated struct VocabularyTheme: Identifiable, Hashable, Sendable {
    let id: String
    let kind: VocabularyThemeKind
    let title: String
    let systemImage: String
    /// A scene to picture while studying the theme.
    let hook: String
    let hanzi: [String]

    init(id: String, kind: VocabularyThemeKind, title: String, systemImage: String, hook: String, words: String) {
        self.id = id
        self.kind = kind
        self.title = title
        self.systemImage = systemImage
        self.hook = hook
        self.hanzi = words.split(whereSeparator: \.isWhitespace).map(String.init)
    }
}

struct VocabularyThemeGroup: Identifiable {
    /// Nil for saved words that are not in any theme yet.
    let theme: VocabularyTheme?
    let cards: [Flashcard]

    var id: String { theme?.id ?? "unsorted" }
}

enum VocabularyThemes {
    static func theme(for hanzi: String) -> VocabularyTheme? {
        for key in HanziNormalizer.lookupKeys(for: hanzi) {
            if let theme = themeByHanzi[key] { return theme }
        }
        return nil
    }

    /// Groups cards by theme in catalog order. Words without a theme come last.
    static func groups(for cards: [Flashcard]) -> [VocabularyThemeGroup] {
        var byTheme: [String: [Flashcard]] = [:]
        var unsorted: [Flashcard] = []
        for card in cards {
            if let theme = theme(for: card.hanzi) {
                byTheme[theme.id, default: []].append(card)
            } else {
                unsorted.append(card)
            }
        }

        var groups: [VocabularyThemeGroup] = all.compactMap { theme in
            guard let themed = byTheme[theme.id], !themed.isEmpty else { return nil }
            let order = Dictionary(theme.hanzi.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
            let sorted = themed.sorted {
                (order[HanziNormalizer.normalize($0.hanzi)] ?? .max) < (order[HanziNormalizer.normalize($1.hanzi)] ?? .max)
            }
            return VocabularyThemeGroup(theme: theme, cards: sorted)
        }
        if !unsorted.isEmpty {
            groups.append(VocabularyThemeGroup(
                theme: nil,
                cards: unsorted.sorted { $0.createdAt > $1.createdAt }
            ))
        }
        return groups
    }

    private static let themeByHanzi: [String: VocabularyTheme] = {
        var lookup: [String: VocabularyTheme] = [:]
        for theme in all {
            for hanzi in theme.hanzi where lookup[HanziNormalizer.normalize(hanzi)] == nil {
                lookup[HanziNormalizer.normalize(hanzi)] = theme
            }
        }
        return lookup
    }()

    static let all: [VocabularyTheme] = [
        VocabularyTheme(
            id: "shopping",
            kind: .scene,
            title: "Shopping, returns & after-sales",
            systemImage: "bag",
            hook: "Your new desk lamp broke. You walk back to the store with the receipt and argue with the clerk about the warranty, a refund, or an exchange.",
            words: """
            投诉 商品 顾客 退 退还 收据 店员 退货 工厂 购买 合格 维修 换货 产品 生产 销售 出厂 保修 发票 购物小票 \
            保修单 保修期 合格证 售后服务 无条件 毛病 小票 货 坏 服务台
            """
        ),
        VocabularyTheme(
            id: "money",
            kind: .scene,
            title: "Money & paying",
            systemImage: "creditcard",
            hook: "You're at the counter with a budget in mind. Cash, card, or scan the QR code? The bill comes to more than you expected.",
            words: "信用卡 便宜 预算 免费 一共 现金 刷卡 价钱 扫描 收费 账单 钞 支付 费用 经济 付款 价格 高价"
        ),
        VocabularyTheme(
            id: "hotel",
            kind: .scene,
            title: "Hotels & sightseeing",
            systemImage: "bed.double",
            hook: "You check in at the hotel front desk, then a tour guide from the travel agency takes your group to the Great Wall, a temple, and a night market.",
            words: "旅馆 宾馆 前台 登记 订 预定 取消 旅行社 导游 游客 长城 庙宇 风景区 参观 夜市 小摊 背包 相机 度假 西藏"
        ),
        VocabularyTheme(
            id: "transport",
            kind: .scene,
            title: "Airport & getting around",
            systemImage: "airplane",
            hook: "At check-in your bag is overweight. After security you lose something, then catch a crowded subway and a bullet train while listening to the announcements.",
            words: """
            护照 签证 证件 证 值机 超重 安检 航班 丢失 失物 窗口 售票 广播 出发 到达 乘坐 乘客 交通工具 地铁 车厢 \
            拥挤 动车 高速 公路 车速 车位 修车摊
            """
        ),
        VocabularyTheme(
            id: "school",
            kind: .scene,
            title: "School & studying abroad",
            systemImage: "graduationcap",
            hook: "You apply for a scholarship to do a master's in China. Picture the library, the canteen, roll call, exams, and the winter break.",
            words: """
            申请 奖学金 入学 本科 硕士 研究生 博士 学位 毕业生 教育 教师 研究 知识 课程 功课 练习 考试 笔记 句 词 \
            点名 图书馆 食堂 操场 校服 寒假
            """
        ),
        VocabularyTheme(
            id: "office",
            kind: .scene,
            title: "Office & work",
            systemImage: "briefcase",
            hook: "The HR department calls a team meeting about a new project plan. Afterward you print the contract, fill out a form, and email your manager.",
            words: """
            部 部门 人事部 经理 人员 团队 开会 会议 项目 方案 效率 报告 文件 表格 填 复印 打印机 邮件 封 客户 \
            贸易 合同 工资 办公 办理 办事 打工 辞职
            """
        ),
        VocabularyTheme(
            id: "home",
            kind: .scene,
            title: "Home & renting",
            systemImage: "house",
            hook: "Your landlord comes over to repair something while you tidy the living room, wipe the kitchen counters, and put things back on the bookshelf.",
            words: "房东 房租 租 公寓 院子 客厅 厨房 家具 柜 书架 台灯 盒子 毛巾 水瓶 刀 修理 收拾 整理 擦"
        ),
        VocabularyTheme(
            id: "salon",
            kind: .scene,
            title: "Hair salon & fashion",
            systemImage: "scissors",
            hook: "The stylist suggests bangs and a perm, warns about hair damage, and tries to sell you a prepaid card. Is the look classic, avant-garde, or outdated?",
            words: "剪发 烫发 刘海儿 发质 损伤 储值卡 形象 干练 时尚 流行 趋势 经典 前卫 过时 衣服 毛衣 皮鞋 图案"
        ),
        VocabularyTheme(
            id: "dining",
            kind: .scene,
            title: "Food, dinners & celebrations",
            systemImage: "fork.knife",
            hook: "At a formal wedding banquet, you raise your glass of wine and give a toast. The waiter brings dim sum, and the chef's dishes are full of chili.",
            words: """
            晚宴 婚礼 举行 正式 场合 场面 客人 祝贺 祝酒 祝酒词 举起 酒水 葡萄酒 服务员 厨师 食材 营养 盐 辣椒 点心 \
            糖果 咖啡
            """
        ),
        VocabularyTheme(
            id: "nature",
            kind: .scene,
            title: "Nature & weather",
            systemImage: "leaf",
            hook: "A mountain hike on a warm day: sunlight through the leaves, pigeons overhead, and a cool breeze near the top.",
            words: "大自然 登山 植物 叶子 贝壳 鸽子 阳光 气温 高温 暖和 凉快 环保"
        ),
        VocabularyTheme(
            id: "health",
            kind: .scene,
            title: "Health, body & safety",
            systemImage: "cross.case",
            hook: "You slip and fall on a dangerous street, a police officer helps you up, and you go to the clinic in pain, sweating, feeling awful.",
            words: "摔倒 危险 警察 诊所 住院 痛 难受 汗 力气 卫生"
        ),
        VocabularyTheme(
            id: "media",
            kind: .scene,
            title: "Media, culture & sports",
            systemImage: "theatermasks",
            hook: "A weekend of culture: a stage play and a piano singer, a TV series at home, reading a magazine, then cheering your team's captain at the stadium.",
            words: "文章 报道 杂志 读者 故事 日记 电视剧 话剧 表演 观众 歌手 钢琴 文化 民族 俱乐部 大赛 体育馆 队员 队长"
        ),
        VocabularyTheme(
            id: "people",
            kind: .scene,
            title: "People & relationships",
            systemImage: "person.2",
            hook: "A family gathering: parents, relatives, a father and son, an old friend you invite to join, and the skilled master who fixes everything.",
            words: "父母 父子 亲戚 友谊 爱情 邀请 加入 聚 师傅 专家"
        ),
        VocabularyTheme(
            id: "town",
            kind: .scene,
            title: "Around town",
            systemImage: "building.2",
            hook: "An evening walk through your neighborhood: past the park, the public toilet sign, and a big hall, in a small town far from the capital.",
            words: "散步 路过 公园 社区 小镇 首都 大厅 公共 厕所 标志"
        ),
        VocabularyTheme(
            id: "online",
            kind: .scene,
            title: "Phone & online",
            systemImage: "message",
            hook: "In your WeChat group, someone sends a voice message and shares a video.",
            words: "群 语音 视频 分享 发送 互联网"
        ),
        VocabularyTheme(
            id: "feelings",
            kind: .idea,
            title: "Feelings & reactions",
            systemImage: "face.smiling",
            hook: "Tie each word to a face. Shocked, awkward, nervous, frustrated, relaxed: picture the expression that goes with each one.",
            words: """
            吃惊 惊讶 意外 好奇 尴尬 紧张 压力 害怕 困扰 沮丧 失望 不满 后悔 满意 放松 平静 享受 希望 渴望 感到 \
            感受 表情 感人 难忘 好笑
            """
        ),
        VocabularyTheme(
            id: "opinions",
            kind: .idea,
            title: "Opinions & thinking",
            systemImage: "lightbulb",
            hook: "What goes on in your head before you speak: your viewpoint, whether something is reasonable or worth it, and what you doubt or oppose.",
            words: "看法 观点 视角 想法 主意 认为 心态 感想 理解 判断 评价 值得 合理 合适 重视 关注 疑惑 怀疑 反对"
        ),
        VocabularyTheme(
            id: "talking",
            kind: .idea,
            title: "Talking & interacting",
            systemImage: "bubble.left.and.bubble.right",
            hook: "What your mouth does in a conversation: explain, mention, remind, suggest, refuse, promise, argue.",
            words: """
            表示 表达 解释 说明 描述 介绍 提到 告知 通知 提醒 总结 询问 回答 回复 回应 联系 谈话 沟通 交流 商量 \
            讨论 争论 矛盾 惹 建议 提议 请求 接受 拒绝 保证 承诺 鼓励 表扬
            """
        ),
        VocabularyTheme(
            id: "personality",
            kind: .idea,
            title: "Personality & abilities",
            systemImage: "person.crop.circle",
            hook: "Describe a friend: brave or shy, careful or careless, strict, honest, patient, capable.",
            words: "友好 诚实 勇敢 敢说 害羞 耐心 爱心 负责 严格 优秀 独立 粗心 能力 能够"
        ),
        VocabularyTheme(
            id: "goals",
            kind: .idea,
            title: "Goals, choices & outcomes",
            systemImage: "flag",
            hook: "A journey from start to finish: a dream, a choice, a challenge, a failure, trying again, and finally succeeding.",
            words: """
            梦想 理想 将来 机会 选择 抉择 决定 面对 逃避 挑战 困难 尝试 放弃 失败 错误 解决 适应 养成 习惯 表现 \
            经历 经验 顺利 获得 赢得 成为
            """
        ),
        VocabularyTheme(
            id: "describing",
            kind: .idea,
            title: "Describing things",
            systemImage: "paintbrush",
            hook: "Adjectives in opposite pairs where you can: thick and thin, convenient and inconvenient, ordinary and wonderful.",
            words: "厚 薄 粗 紧 亮 迟 便于 不便 普通 平常 精彩 著名 复杂 详细 具体 直接 丰富 实际 极端 临时 繁忙 陌生 国际"
        ),
        VocabularyTheme(
            id: "amounts",
            kind: .idea,
            title: "Amounts, change & comparison",
            systemImage: "chart.bar",
            hook: "Words about how much, which ones, and how things compare: all, some, part of, one of, more than, same as.",
            words: """
            全部 整个 所有 任何 各个 各自 多数 有些 部分 之一 其他 另 左右 比例 遍 有限 缺少 包括 包含 增加 \
            超过 改变 产生 引起 速度 相同 共同 相互 相对 符合
            """
        ),
        VocabularyTheme(
            id: "connectors",
            kind: .idea,
            title: "Connecting words",
            systemImage: "link",
            hook: "The glue between clauses. Learn them in families: contrast (然而, 却), even if (即使, 即便), no matter (无论, 不论), according to (根据, 按照).",
            words: "然而 却 相反 否则 不但 再说 即使 即便 要是 无论 不论 根据 按照 对于 随着 比如 是否 如何 何"
        ),
        VocabularyTheme(
            id: "adverbs",
            kind: .idea,
            title: "Time, degree & attitude adverbs",
            systemImage: "clock",
            hook: "Small words that set the mood of a sentence: surprise (竟然, 忽然), hedging (也许, 恐怕, 似乎), timing (立刻, 终于, 提前).",
            words: """
            突然 忽然 竟然 也许 恐怕 似乎 一定 确实 实在 究竟 立刻 赶快 终于 提前 本来 重新 又 偶尔 将 几乎 \
            稍微 甚至 仅 无法 无处 不小心
            """
        ),
        VocabularyTheme(
            id: "actions",
            kind: .idea,
            title: "Everyday actions",
            systemImage: "figure.walk",
            hook: "Physical verbs you can act out: turn around, nod, check, drop, rush, receive.",
            words: "转 转身 点头 动作 掉 赶 迟到 遇到 听到 接到 收到 查看 查找 检查 使用 利用 提供 保持 存 造 集合"
        ),
        VocabularyTheme(
            id: "concepts",
            kind: .idea,
            title: "Abstract concepts",
            systemImage: "brain",
            hook: "Nouns for ideas: reason, purpose, situation, way. They often answer the question words why, how, and what.",
            words: "原因 理由 目的 意义 作用 情况 条件 方式 方面 好处 坏处 内容 信息 来源 材料 基础 顺序 规定 节 道 自由 气氛"
        ),
        VocabularyTheme(
            id: "location",
            kind: .idea,
            title: "Position & location",
            systemImage: "mappin.and.ellipse",
            hook: "Where something is: nearby, underneath, all around, at an address.",
            words: "位置 地址 当地 附近 周围 底部 底下"
        ),
    ]
}
