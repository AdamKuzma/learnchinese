import CoreGraphics
import SwiftUI

private extension View {
    /// Cover the full icon and label without changing their layout or normal hit targets.
    func lookup(_ word: @autoclosure @escaping () -> JadeWord?, in journal: JadeJournal?,
                dark: Bool = false) -> some View {
        overlay {
            if let journal, journal.active, let entry = word() {
                Button { journal.selected = entry } label: {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(JadePaper.gold.opacity(0.1))
                        .strokeBorder((dark ? JadePaper.gold : JadePaper.red).opacity(0.6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(entry.chinese)
            }
        }
    }
}

/// One encounter, or the player's own inventory when there is no speaker.
@Observable final class JadePlayPanel {
    let npc: JadeCharacter?
    let greeting: JadeLine
    let roots: [JadeExchange]
    var topic: UUID? { didSet { resetSpeech() } }
    var rentals = false
    var confirming: JadeRental?
    var shopping = false
    var book = false
    var collectibles = false
    var showingBooks = false
    var reading: JadeBook? { didSet { page = 0 } }
    private(set) var page = 0
    var gift: Bool { story == "gift" }
    var rewards = false

    func turnPage(_ delta: Int) {
        guard let reading else { return }
        page = min(max(0, page + delta), reading.pages.count - 1)
    }

    var quests = false
    var questDetail = false
    var story: String? { didSet { resetSpeech() } }
    var observation: JadeLine?
    var inspection: String?
    private var speechPages: [JadeLine] = []
    private(set) var speechPage = 0
    var spokenLine: JadeLine { speechPages[speechPage] }
    var hasMoreSpeech: Bool { speechPage + 1 < speechPages.count }

    func continueSpeech() {
        if hasMoreSpeech { speechPage += 1 }
    }

    private func resetSpeech() {
        let line = story.map(JadeQuestScript.line) ?? npc?.dialogue.first { $0.id == topic }?.answer ?? greeting
        speechPage = 0
        speechPages = line.speechPages
    }

    var speechLine: JadeSpeechLine? {
        if inspection != nil, let observation {
            let player = JadeCharacter(id: observation.id, name: "我", appearance: JadeAppearance(face: .male),
                                       voiceID: "LjBeyznFen1k3zaKo7qS")
            return JadeSpeechLine(player, observation)
        }
        guard let npc, !shopping, !rentals, !book, !quests, observation == nil else { return nil }
        return JadeSpeechLine(npc, spokenLine)
    }
    var buying = true
    var receipt: (message: String, failed: Bool)?

    init(npc: JadeCharacter?, encounter: (JadeLine, [JadeExchange])? = nil) {
        self.npc = npc
        greeting = encounter?.0 ?? npc?.greetings.first ?? JadeLine("你好！")
        roots = encounter?.1 ?? npc?.dialogue.filter { $0.parentID == nil } ?? []
        resetSpeech()
    }
}

// WorldKit is also compiled without the mobile game's styles and vocabulary.
enum JadePaper {
    static let wood = Color(red: 0.21, green: 0.13, blue: 0.09)
    static let parchment = Color(red: 0.96, green: 0.91, blue: 0.78)
    static let red = Color(red: 0.65, green: 0.21, blue: 0.14)
    static let gold = Color(red: 0.95, green: 0.73, blue: 0.31)
}

struct JadeConversationView: View {
    @Environment(JadeJournal.self) private var journal: JadeJournal?
    let panel: JadePlayPanel
    let art: JadeArt
    @Binding var bag: JadeBag
    let back: () -> Void
    let close: () -> Void
    var visit: ((JadeRental) -> Void)?
    var showShortcuts = false
    @AppStorage("jade.dialogue.pinyin") private var pinyin = false
    @AppStorage("jade.dialogue.english") private var english = false
    @AppStorage(JadeSpeech.muteKey) private var muted = false
    @Environment(\.jadeSpeechProvider) private var provider
    @Environment(\.scenePhase) private var phase
    @State private var speech = JadeSpeech()

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.35).ignoresSafeArea().onTapGesture(perform: back)
            VStack(spacing: 8) {
                header
                if panel.shopping {
                    HStack(spacing: 6) {
                        shopTab("买入", buying: true)
                        shopTab("卖出", buying: false)
                    }
                }
                if panel.rewards {
                    rewardItems
                } else if panel.collectibles {
                    JadeBooks(panel: panel, quest: bag.quest, pinyin: pinyin, english: english, back: back)
                } else if panel.quests, let journal {
                    @Bindable var state = panel
                    ScrollView {
                        JadeQuestLog(quest: bag.quest, journal: journal, detail: $state.questDetail)
                    }
                    .id(panel.questDetail)
                    .frame(maxHeight: .infinity)
                    if panel.questDetail {
                        Button("返回", action: back).buttonStyle(JadeButtonStyle(finish: .walnut))
                    }
                } else if let observation = panel.observation {
                    ScrollView {
                        JadePhrase(line: observation, size: 20, pinyin: pinyin, english: english)
                            .padding(10)
                    }.frame(maxHeight: 186)
                    if let name = panel.inspection {
                        Button {
                            _ = bag.inspect(name)
                            close()
                        } label: {
                            PixelText(text: bag.quest.inspected.contains(name) ? "已检查" : "确认", scale: 2)
                        }
                        .buttonStyle(JadeButtonStyle(finish: .jade))
                        .keyboardShortcut(.defaultAction)
                    }
                } else if panel.book, let journal {
                    ScrollView {
                        if journal.words.isEmpty {
                            #if os(macOS)
                            Text("按住 ⌘ 点击物品或对话中的词语，再点击书签收藏。").padding()
                            #else
                            Text("点击“词”查看对话中的词语，再点击书签收藏。").padding()
                            #endif
                        } else {
                            LazyVStack(spacing: 6) {
                                ForEach(journal.words) { word in
                                    JadeWordCard(word: word, journal: journal, inBook: true)
                                }
                            }
                        }
                    }
                    .frame(maxHeight: .infinity)
                } else { ViewThatFits(in: .vertical) {
                    contents
                    ScrollView { contents }
                        .scrollBounceBehavior(.basedOnSize)
                        .id(panel.topic)
                        .id(panel.story)
                        .id(panel.speechPage)
                        .id(panel.shopping)
                        .id(panel.rentals)
                        .id(panel.buying)
                } }
                if panel.npc != nil {
                    HStack(spacing: 8) {
                        if panel.gift {
                            if !panel.hasMoreSpeech {
                                Button("谢谢你！", action: close).keyboardShortcut(.cancelAction)
                            }
                        } else if panel.shopping || panel.rentals {
                            Button(action: back) {
                                HStack(spacing: 4) {
                                    JadeMark(kind: .back)
                                    PixelText(text: "返回", scale: 2)
                                }
                            }
                            .keyboardShortcut(.cancelAction)
                        } else if panel.topic != nil || panel.story != nil {
                            Button(action: back) {
                                PixelText(text: "换个话题", scale: 2)
                            }
                            .keyboardShortcut(.cancelAction)
                        } else {
                            Button(action: close) { PixelText(text: "再见", scale: 2) }
                                .keyboardShortcut(.cancelAction)
                        }
                    }
                    .buttonStyle(JadeButtonStyle(finish: .walnut))
                }
            }
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(JadePaper.wood)
            .padding(18)
            .frame(maxWidth: 600)
            .background(JadeSurface(finish: .parchment).shadow(color: .black.opacity(0.45), radius: 3, y: 5))
            .padding(10)
            .padding(.top, journal?.selected == nil ? 0 : 98)
            #if os(iOS)
            .padding(.top, 40) // Keep the host's Leave World button clear in landscape.
            #endif
        }
        .onChange(of: muted ? nil : panel.speechLine, initial: true) { _, line in
            speech.play(line, provider: provider)
        }
        .onChange(of: phase) { _, value in if value != .active { speech.stop() } }
        .onDisappear { speech.stop() }
    }

    private func shopTab(_ label: String, buying: Bool) -> some View {
        let selected = panel.buying == buying
        return Button {
            if journal?.active == true {
                journal?.selected = JadeWord(label, buying ? "Buy" : "Sell")
                return
            }
            journal?.selected = nil
            panel.receipt = nil
            panel.buying = buying
        } label: {
            HStack(spacing: 4) {
                if selected { JadeMark(kind: .next, size: 13.5).foregroundStyle(JadePaper.gold) }
                PixelText(text: label, scale: 2, dark: !selected)
            }
        }
        .buttonStyle(JadeButtonStyle(finish: selected ? .jade : .paper))
        .lookup(JadeWord(label, buying ? "Buy" : "Sell"), in: journal, dark: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var rewardItems: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 8)], spacing: 8) {
            reward(JadeBook.teaHouse.title) { JadeBookCover(book: .teaHouse, scale: 2) }
            reward("100 经验") {
                Image(systemName: "star.fill").font(.title).foregroundStyle(JadePaper.gold)
                    .shadow(color: JadePaper.wood, radius: 0, y: 2)
            }
            reward("100 金币") { JadeBadge(kind: .coin) }
            reward("盆栽") {
                if let image = art.image("n_pot_peony") {
                    Image(decorative: image, scale: 1).interpolation(.none).resizable().scaledToFit()
                }
            }
        }
    }

    private func reward(_ name: String, @ViewBuilder icon: () -> some View) -> some View {
        VStack(spacing: 6) {
            icon().frame(width: 40, height: 40)
            JadeWordLine(text: name, size: 16)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(JadeSurface(finish: .well))
    }

    private var header: some View {
        let quest = panel.quests || panel.observation != nil || panel.rewards
        let menu = panel.rewards ? ("奖励", "Rewards", "")
            : panel.collectibles ? ("收藏品", "Collectibles", "[C]")
            : panel.inspection != nil ? ("我", "I; me", "")
            : quest ? ("任务", "Quests", "[Q]")
            : panel.book ? ("生词本", "Vocabulary journal", "[J]") : ("背包", "Inventory", "[I]")
        let title = panel.npc?.name ?? menu.0
        return HStack(spacing: 7) {
            Group {
                if let npc = panel.npc {
                    Image(decorative: npc.appearance.sprite(), scale: 1)
                        .interpolation(.none).resizable().frame(width: 52, height: 80)
                        .frame(width: 44, height: 44, alignment: .top).clipped()
                } else if panel.collectibles {
                    JadeBookCover(book: .teaHouse, scale: 2)
                } else if quest {
                    JadeQuestBadge(scale: 2)
                } else {
                    JadeBadge(kind: panel.book ? .journal : .satchel)
                }
            }
            .frame(width: 48, height: 48)
            .background(JadeSurface(finish: .well))
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    PixelText(text: title, scale: 2, gold: true, truncates: true)
                        .lookup(panel.npc == nil ? JadeWord(title, menu.1)
                                    : JadeWord(title, person: true), in: journal, dark: true)
                    if showShortcuts, panel.npc == nil, !menu.2.isEmpty {
                        PixelText(text: menu.2, scale: 1.5)
                    }
                }
                if panel.shopping, let receipt = panel.receipt {
                    Text(receipt.message)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(receipt.failed ? Color(red: 1, green: 0.73, blue: 0.62) : .white)
                        .minimumScaleFactor(0.8)
                        .lineLimit(2)
                } else if panel.shopping {
                    PixelText(text: "商店", scale: 2, truncates: true)
                        .lookup(JadeWord("商店", "Shop"), in: journal, dark: true)
                } else if let title = panel.npc?.occupation, !title.isEmpty {
                    Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(JadePaper.parchment)
                        .lookup(JadeWord(title), in: journal, dark: true)
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            if (panel.npc != nil || panel.observation != nil || panel.reading != nil) && !panel.shopping && !panel.rentals {
                #if os(iOS)
                if let journal {
                    @Bindable var journal = journal
                    hint("词", "查词", $journal.touchLookup)
                }
                #endif
                hint("拼", "拼音", $pinyin)
                hint("译", "英文翻译", $english)
            } else if panel.quests || panel.collectibles || panel.rewards {
                #if os(iOS)
                if let journal {
                    @Bindable var journal = journal
                    hint("词", "查词", $journal.touchLookup)
                }
                #else
                if panel.quests { JadeCoins(amount: bag.coins, compact: true) }
                #endif
            } else if !panel.book {
                JadeCoins(amount: bag.coins, compact: true)
            }
            Button(action: close) {
                JadeMark(kind: .close)
            }
            .buttonStyle(JadeButtonStyle(finish: .cinnabar))
            .frame(width: 44)
            .keyboardShortcut(panel.npc == nil && !panel.questDetail && !panel.showingBooks ? .cancelAction : nil)
            .accessibilityLabel("关闭")
        }
        .padding(7)
        .background(JadeSurface(finish: .hardwood))
    }

    private func hint(_ text: String, _ title: String, _ enabled: Binding<Bool>) -> some View {
        Button { enabled.wrappedValue.toggle() } label: {
            Text(text).font(.system(size: 18, weight: .bold))
                .foregroundStyle(enabled.wrappedValue ? Color.white : JadePaper.wood)
        }
        .buttonStyle(JadeButtonStyle(finish: enabled.wrappedValue ? .jade : .paper))
        .frame(width: 44)
        .help(title).accessibilityLabel(title)
        .accessibilityAddTraits(enabled.wrappedValue ? .isSelected : [])
    }

    @ViewBuilder private var contents: some View {
        if let npc = panel.npc {
            if panel.rentals {
                rentals(npc)
            } else if panel.shopping {
                JadeShop(npc: npc, panel: panel, bag: $bag)
            } else {
                dialogue(npc)
            }
        } else {
            inventory
        }
    }

    private func dialogue(_ npc: JadeCharacter) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 6) {
                JadePhrase(line: panel.spokenLine, size: 22, pinyin: pinyin, english: english)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let line = panel.speechLine {
                    let label = muted ? "已静音" : speech.failed ? "重试 ElevenLabs 语音" : "重播语音"
                    Button { speech.play(line, provider: provider) } label: {
                        if speech.loading {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: muted ? "speaker.slash.fill" : speech.failed ? "arrow.clockwise" : "speaker.wave.2.fill")
                        }
                    }
                    .buttonStyle(JadeButtonStyle(finish: .paper))
                    .frame(width: 44)
                    .disabled(muted || speech.loading)
                    .accessibilityLabel(label).help(label)
                }
            }
            if panel.hasMoreSpeech {
                response(JadeLine("继续", "Jìxù", "Continue"), action: panel.continueSpeech)
            } else {
                replies(npc)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func replies(_ npc: JadeCharacter) -> some View {
        let choices = panel.story != nil ? [] : panel.topic == nil
            ? panel.roots.filter { $0.homeJob == nil || $0.homeJob == bag.nextJob }
            : npc.dialogue.filter { $0.parentID == panel.topic }
        return VStack(alignment: .leading, spacing: 8) {
            if let receipt = panel.receipt, receipt.failed {
                Text(receipt.message).foregroundStyle(JadePaper.red)
            }
            if !panel.gift && panel.topic == nil {
                ForEach(bag.quest.questions(for: npc.questName, after: panel.story), id: \.self) { key in
                    response(JadeQuestScript.line(key), quest: true) {
                        panel.story = bag.questReply(key, npc: npc, after: panel.story)
                    }
                }
            }
            ForEach(choices) { exchange in
                let job = exchange.parentID == nil ? nil : exchange.homeJob
                response(exchange.question, price: job?.price) {
                    if let job {
                        do { try bag.commission(job) }
                        catch { panel.receipt = (error.localizedDescription, true); return }
                    }
                    panel.receipt = nil
                    panel.topic = exchange.id
                }
            }
            // Keep follow-up choices together until the current exchange ends.
            if !panel.gift && (panel.topic == nil || choices.isEmpty) && (panel.story == nil || panel.story == "mei") {
                if npc.shopEnabled && (npc.questName != "王梅" || bag.quest.gardening) {
                    let buying = npc.offers.contains(where: \.sells)
                    let line = buying
                        ? JadeLine("我想看看您这儿都卖些什么。", "Wǒ xiǎng kànkan nín zhèr dōu mài xiē shénme.", "I'd like to see what you have for sale.")
                        : JadeLine("我有些东西想卖，您收吗？", "Wǒ yǒu xiē dōngxi xiǎng mài, nín shōu ma?", "I have a few things to sell. Would you buy them?")
                    response(line, badge: .satchel) {
                        panel.receipt = nil
                        panel.buying = buying
                        panel.shopping = true
                    }
                }
                if npc.showsRentals == true {
                    response(JadeLine("我想租房，能带我看看吗？", "Wǒ xiǎng zū fáng, néng dài wǒ kànkan ma?",
                                      "I'm looking for a place to rent. Could you show me around?"), badge: .coin) {
                        panel.receipt = nil
                        panel.rentals = true
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func response(_ line: JadeLine, badge: JadeBadge.Kind? = nil, price: Int? = nil, quest: Bool = false,
                          action: @escaping () -> Void) -> some View {
        let label = HStack(spacing: 8) {
                if quest {
                    JadeQuestBadge(scale: 1.25)
                } else if let badge {
                    JadeBadge(kind: badge, scale: 1.25)
                } else {
                    JadeMark(kind: .next).foregroundStyle(JadePaper.red)
                }
                JadePhrase(line: line, size: 17, pinyin: pinyin, english: english)
                Spacer(minLength: 0)
                if let price {
                    JadeBadge(kind: .coin, scale: 1.25)
                    PixelText(text: String(price), scale: 1.5, dark: true)
                }
            }
            .padding(.vertical, 9)
        if journal?.active == true {
            label.padding(.horizontal, 10).padding(.bottom, 2)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(JadeSurface(finish: .paper))
        } else {
            Button {
                journal?.selected = nil
                action()
            } label: { label }
            .buttonStyle(JadeButtonStyle(finish: .paper))
        }
    }

    private func rentals(_ npc: JadeCharacter) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tour for free. Rent one home for this play session. Exit through the bottom doorway.")
                .font(.callout)
            ForEach(JadeRental.allCases, id: \.self) { home in
                VStack(alignment: .leading, spacing: 6) {
                    Text(home.rawValue).font(.headline)
                        .lookup(JadeWord(home.rawValue), in: journal)
                    Text(home == .garden ? "Quiet · separate lounge · 16 × 10" : "Central · compact studio · 11 × 10")
                    Text("Rent \(home.rent) + deposit \(home.deposit) = \(home.total) gold")
                    HStack {
                        if let visit {
                            Button("看房") { visit(home) }
                        }
                        if bag.rental == home {
                            Text("已租 · Rented")
                        } else if bag.rental == nil {
                            Button(panel.confirming == home ? "确认 · \(home.total)" : "租下") {
                                guard panel.confirming == home else { panel.confirming = home; return }
                                do { try bag.rent(home, from: npc) }
                                catch { panel.receipt = (error.localizedDescription, true) }
                                panel.confirming = nil
                            }.disabled(bag.coins < home.total)
                            if panel.confirming == home { Button("取消") { panel.confirming = nil } }
                        }
                    }.buttonStyle(JadeButtonStyle(finish: .jade))
                }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(JadeSurface(finish: .well))
            }
            if let message = panel.receipt?.message { Text(message) }
        }
    }

    private var inventory: some View {
        let seeds = JadeCrop.allCases.filter { bag.count($0.seed) > 0 }
        let items = JadeCrop.allCases.map(\.produce).filter { bag.count($0) > 0 }
        let goods = JadeItem.allCases.filter { !JadeItem.farmItems.contains($0) && bag.count($0) > 0 }
        let slots = [GridItem(.flexible()), GridItem(.flexible())]
        let hasChair = bag.quest.stage >= .mei && !bag.quest.furnished
        let hasQuestItems = bag.quest.sticks > 0 || bag.quest.bamboo > 0 || hasChair
        return VStack(spacing: 8) {
            if hasQuestItems {
                section(JadeWord("任务物品", "Quest items"))
                LazyVGrid(columns: slots, spacing: 8) {
                    if bag.quest.sticks > 0 { questItem("木棍", "Stick", "n_stick", bag.quest.sticks) }
                    if bag.quest.bamboo > 0 { questItem("竹子", "Bamboo", "n_bamboo_shoot", bag.quest.bamboo) }
                    if hasChair {
                        questItem("椅子", "Chair", bag.quest.plan == .new ? "i_armchair_jade" : "i_chair_right", 1)
                    }
                }
            }
            if bag.quest.complete { JadeWordLine(text: "经验 ×\(bag.quest.xp)", size: 16) }
            if let home = bag.rental {
                Text(home.rawValue)
                    .lookup(JadeWord(home.rawValue), in: journal)
                if let visit {
                    Button("回家") { visit(home) }.buttonStyle(JadeButtonStyle(finish: .jade))
                }
            }
            if seeds.isEmpty && items.isEmpty && goods.isEmpty && !hasQuestItems && bag.rental == nil {
                JadePhrase(line: JadeLine("背包是空的。", "Bēibāo shì kōng de.", "Your bag is empty."), size: 18,
                           pinyin: pinyin, english: english)
                    .padding(.vertical, 12)
            }
            if !seeds.isEmpty {
                section(JadeWord("种子", "Seeds"), hint: "在耕地上播种")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 8)], spacing: 8) {
                    ForEach(seeds, id: \.self) { crop in
                        let selected = bag.selectedSeed == crop
                        Button {
                            if journal?.active == true {
                                journal?.selected = JadeWord(crop.seed.chinese, crop.seed.name)
                                return
                            }
                            bag.select(selected ? nil : crop)
                            close()
                        } label: {
                            HStack(spacing: 6) {
                                JadeItemLabel(item: crop.seed, quantity: bag.count(crop.seed))
                                PixelText(text: selected ? "取消" : "选择", scale: 1.5)
                                    .frame(width: 60, height: 34)
                                    .background(JadeSurface(finish: selected ? .walnut : .jade))
                            }
                            .padding(.vertical, 7)
                        }
                        .buttonStyle(JadeButtonStyle(finish: .paper, inset: 8))
                        .lookup(JadeWord(crop.seed.chinese, crop.seed.name), in: journal)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            if !items.isEmpty || !goods.isEmpty {
                section(goods.isEmpty ? JadeWord("蔬菜", "Vegetables") : JadeWord("物品", "Items"))
                LazyVGrid(columns: slots, spacing: 8) {
                    ForEach(items + goods, id: \.self) { item in
                        JadeItemLabel(item: item, quantity: bag.count(item))
                            .padding(8)
                            .background(JadeSurface(finish: .well))
                            .lookup(JadeWord(item.chinese, item.name), in: journal)
                    }
                }
            }
        }
    }

    private func questItem(_ name: String, _ english: String, _ asset: String, _ quantity: Int) -> some View {
        JadeItemLabel(name: name, quantity: quantity) {
            if let image = art.image(asset) {
                Image(decorative: image, scale: 1)
                    .interpolation(.none).resizable().scaledToFit()
                    .frame(width: 32, height: 32)
            }
        }
        .padding(8)
        .background(JadeSurface(finish: .well))
        .lookup(JadeWord(name, english), in: journal)
    }

    private func section(_ title: JadeWord, hint: String = "") -> some View {
        HStack(spacing: 6) {
            PixelText(text: title.chinese, scale: 1.5, dark: true)
                .lookup(title, in: journal)
            Rectangle().fill(JadePaper.red.opacity(0.45)).frame(height: 2)
            if !hint.isEmpty { Text(hint).font(.system(size: 12, weight: .medium)) }
        }
        .padding(.horizontal, 3).frame(minHeight: 22)
    }
}

private struct JadeShop: View {
    @Environment(JadeJournal.self) private var journal: JadeJournal?
    let npc: JadeCharacter
    let panel: JadePlayPanel
    @Binding var bag: JadeBag
    private var buying: Bool { panel.buying }

    var body: some View {
        let offers = npc.offers.filter { buying ? $0.sells : $0.buys && bag.count($0.item) > 0 }
        if offers.isEmpty {
            Text(buying ? "Nothing for sale." : "Nothing in your bag to sell here.").padding()
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 276), spacing: 8)], spacing: 8) {
                ForEach(offers) { offer in
                    HStack(spacing: 6) {
                        JadeItemLabel(item: offer.item, detail: availability(offer))
                        actions(offer)
                    }
                    .padding(9)
                    .background(JadeSurface(finish: .well))
                    .lookup(JadeWord(offer.item.chinese, offer.item.name), in: journal)
                }
            }
        }
    }

    private func availability(_ offer: JadeOffer) -> String {
        if buying {
            let stock = offer.unlimited ? "∞" : String(bag.remaining(offer, at: npc))
            return "Stock: \(stock)"
        }
        let owned = "Owned: \(bag.count(offer.item))"
        guard let quota = bag.quota(offer, at: npc) else { return owned }
        return "\(owned)\nCan sell: \(quota)"
    }

    private func actions(_ offer: JadeOffer) -> some View {
        let price = buying ? offer.price : offer.payout
        let soldOut = buying && !offer.unlimited && bag.remaining(offer, at: npc) <= 0
        let limit = !buying && bag.quota(offer, at: npc) == 0
        let title = soldOut ? "已售罄" : limit ? "已达上限" : buying ? "购买" : "出售"
        return VStack(spacing: 3) {
            HStack(spacing: 4) {
                JadeBadge(kind: .coin, scale: 1.25)
                PixelText(text: String(price), scale: price < 1000 ? 2 : 1.5, dark: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(price)枚金币")
            Button { trade(offer) } label: {
                PixelText(text: title, scale: soldOut || limit ? 1.5 : 2)
            }
            .buttonStyle(JadeButtonStyle(finish: soldOut || limit ? .walnut : buying ? .jade : .cinnabar))
            .disabled(soldOut || limit)
            .accessibilityLabel("\(title) · \(offer.item.chinese)")
        }
        .frame(width: 104)
    }

    private func trade(_ offer: JadeOffer) {
        if journal?.active == true {
            journal?.selected = JadeWord(offer.item.chinese, offer.item.name)
            return
        }
        do {
            try bag.trade(offer, at: npc, buying: buying)
            let message = buying ? "Bought 1 · −\(offer.price) gold" : "Sold 1 · +\(offer.payout) gold"
            panel.receipt = (message, false)
        } catch {
            panel.receipt = (error.localizedDescription, true)
        }
    }
}

private struct JadeItemLabel<Icon: View>: View {
    let name: String
    var quantity: Int?
    var detail: String?
    let icon: Icon

    init(item: JadeItem, quantity: Int? = nil, detail: String? = nil) where Icon == JadeItemIcon {
        self.name = item.chinese
        self.quantity = quantity
        self.detail = detail
        self.icon = JadeItemIcon(item: item)
    }

    init(name: String, quantity: Int, @ViewBuilder icon: () -> Icon) {
        self.name = name
        self.quantity = quantity
        self.icon = icon()
    }

    var body: some View {
        HStack(spacing: 6) {
            icon
                .padding(.bottom, quantity == nil ? 0 : 8)
                .frame(width: 46, height: 50)
                .background(JadeSurface(finish: .hardwood))
                .overlay(alignment: .bottom) {
                    if let quantity {
                        PixelText(text: "×\(quantity)", scale: quantity < 1000 ? 1.5 : 1, gold: true)
                            .padding(.bottom, 3)
                            .accessibilityLabel("数量：\(quantity)")
                    }
                }
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.system(size: 17, weight: .bold))
                if let detail {
                    Text(detail).font(.system(size: 12, weight: .semibold)).monospacedDigit()
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 3)
                }
            }
            .lineLimit(1).minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Show pronunciation only where Mandarin transliteration adds information.
struct JadePhrase: View {
    let line: JadeLine
    let size: CGFloat
    let pinyin: Bool
    let english: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if pinyin, let reading = line.pinyin.isEmpty ? line.text.applyingTransform(.mandarinToLatin, reverse: false) : line.pinyin,
               reading != line.text {
                Text(reading).font(.system(size: size * 0.75, weight: .medium))
                    .foregroundStyle(JadePaper.red)
            }
            JadeWordLine(text: line.text, size: size)
            if english && !line.english.isEmpty {
                Text(line.english).font(.system(size: 14, weight: .medium))
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

