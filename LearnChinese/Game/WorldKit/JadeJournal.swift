import CoreGraphics
import SwiftUI

struct JadeWord: Codable, Equatable, Identifiable {
    let chinese: String
    private let gloss: String
    private let dictionaryEntry: Bool?
    private enum CodingKeys: String, CodingKey { case chinese, gloss = "english", dictionaryEntry }
    var english: String {
        // Follow glossary corrections without replacing custom bilingual object labels.
        if dictionaryEntry == true || (dictionaryEntry == nil && Self.oldGlosses[chinese] == gloss) {
            return JadeLexicon.definition(chinese) ?? gloss
        }
        return gloss
    }
    private static let oldGlosses = [
        "了解": "find out about", "找": "look for", "情况": "condition; situation", "房子": "house",
        "安顿": "settle in", "检查": "check; inspect", "损坏": "damage; be damaged", "修理": "repair",
        "预算": "budget", "节省": "save; economize", "院子": "courtyard", "任务": "quest",
        "放心": "rest assured", "明白": "understand", "打算": "plan", "要不": "how about"
    ]
    var id: String { chinese }

    var pinyin: String? {
        if let item = JadeItem.allCases.first(where: { $0.chinese == chinese }) { return item.pinyin }
        if let reading = Self.readings[chinese] { return reading }
        guard let reading = chinese.applyingTransform(.mandarinToLatin, reverse: false),
              reading != chinese else { return nil }
        return reading
    }

    // Names and common readings that are ambiguous without the surrounding sentence.
    private static let readings = [
        "怪不得": "guàibude", "收藏品": "shōucángpǐn", "小记": "xiǎojì", "翻翻": "fānfān",
        "手艺": "shǒuyì", "手艺人": "shǒuyìrén", "把手": "bǎshou", "搭把手": "dā bǎ shǒu",
        "地板": "dìbǎn", "楼上": "lóushàng", "楼下": "lóuxià", "朝向": "cháoxiàng",
        "睡着": "shuìzháo", "长大": "zhǎngdà", "长住": "chángzhù", "熟能生巧": "shú néng shēng qiǎo",
        "了解": "liǎojiě", "情况": "qíngkuàng", "房子": "fángzi",
        "安顿": "āndùn", "检查": "jiǎnchá", "损坏": "sǔnhuài", "修理": "xiūlǐ",
        "家具": "jiājù", "材料": "cáiliào", "预算": "yùsuàn", "质量": "zhìliàng",
        "节省": "jiéshěng", "收入": "shōurù", "种植": "zhòngzhí", "院子": "yuànzi",
        "木棍": "mùgùn", "竹子": "zhúzi", "椅子": "yǐzi", "种菜": "zhòngcài",
        "王梅": "Wáng Méi", "陈伯": "Chén Bó", "林小雨": "Lín Xiǎoyǔ",
        "周建国": "Zhōu Jiànguó", "李明": "Lǐ Míng", "林梅": "Lín Méi",
        "背包": "bēibāo", "种子": "zhǒngzi", "公告栏": "gōnggàolán",
        "的": "de", "了": "le", "着": "zhe", "吗": "ma", "呢": "ne",
        "什么": "shénme", "为什么": "wèishénme", "东西": "dōngxi"
    ]

    init(_ chinese: String, _ english: String) {
        self.chinese = chinese
        self.gloss = english
        self.dictionaryEntry = JadeLexicon.definition(chinese) == english
    }

    init?(_ title: String, person: Bool = false) {
        let parts = title.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count == 2, parts[0].range(of: #"\p{Han}"#, options: .regularExpression) != nil, !parts[1].isEmpty {
            self.init(parts[0], parts[1])
            return
        }
        let occupations = ["Tea house owner": "茶馆老板", "Tea house keeper": "茶馆店主",
                           "Retired bamboo farmer": "退休竹农", "Carpenter": "木匠",
                           "Property manager": "物业经理", "Neighbor · Photographer": "邻居兼摄影师"]
        if !person, let chinese = occupations[title] {
            self.init(chinese, title)
        } else if let english = JadeLexicon.definition(title) {
            self.init(title, english)
        } else if person, let reading = title.applyingTransform(.mandarinToLatin, reverse: false), reading != title {
            self.init(title, reading.capitalized)
        } else { return nil }
    }

    init?(_ object: JadeObject, art: JadeArt) {
        if let name = JadeObjectNames.name(for: object, art: art) {
            self.init(name.chinese, name.english)
        } else if !object.interaction.isEmpty {
            self.init(object.interaction, "")
        } else { return nil }
    }
}

/// Bookmarks belong to the learner, not to the editable world or the current bag.
@Observable final class JadeJournal {
    private let defaults: UserDefaults
    private let key = "jade.journal.words.v1"
    private(set) var words: [JadeWord]
    var selected: JadeWord?
    var command = false
    var touchLookup = false
    var active: Bool { command || touchLookup }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        words = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([JadeWord].self, from: $0) } ?? []
    }

    func toggle(_ word: JadeWord) {
        if let index = words.firstIndex(where: { $0.id == word.id }) {
            words.remove(at: index)
        } else {
            words.insert(word, at: 0)
        }
        defaults.set(try? JSONEncoder().encode(words), forKey: key)
    }
}

struct JadeWordCard: View {
    let word: JadeWord
    let journal: JadeJournal
    var inBook = false

    var body: some View {
        let saved = inBook || journal.words.contains { $0.id == word.id }
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(word.chinese).font(.system(size: 20, weight: .bold))
                if let pinyin = word.pinyin, pinyin != word.english {
                    Text(pinyin)
                        .font(.system(size: inBook ? 15 : 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(inBook ? JadePaper.red : JadePaper.gold)
                }
                if !word.english.isEmpty {
                    Text(word.english).font(.system(size: 14, weight: .medium, design: .rounded))
                }
            }
            .foregroundStyle(inBook ? JadePaper.wood : JadePaper.parchment)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 6)
            if inBook { Spacer(minLength: 0) }
            if !word.english.isEmpty {
                Button { journal.toggle(word) } label: { JadeMark(kind: saved ? .saved : .bookmark) }
                    .buttonStyle(JadeButtonStyle(finish: saved ? .jade : .walnut))
                    .frame(width: 44)
                    .help(saved ? "移出生词本" : "存入生词本")
                    .accessibilityLabel(saved ? "移出生词本" : "存入生词本")
            }
            if !inBook {
                Button { journal.selected = nil } label: { JadeMark(kind: .close) }
                    .buttonStyle(JadeButtonStyle(finish: .cinnabar))
                    .frame(width: 44).accessibilityLabel("关闭")
            }
        }
        .padding(9)
        .background(JadeSurface(finish: inBook ? .well : .hardwood))
        .frame(maxWidth: 540)
    }
}

struct JadeWordLine: View {
    @Environment(JadeJournal.self) private var journal: JadeJournal?
    @State private var hovered: Int?
    let text: String
    let size: CGFloat

    var body: some View {
        let parts = JadeLexicon.segments(text)
        let active = journal?.active == true
        WordWrap {
            ForEach(parts.indices, id: \.self) { i in
                let part = parts[i]
                let label = Text(verbatim: part.text).font(.system(size: size, weight: .semibold))
                if active, let english = part.english {
                    Button { journal?.selected = JadeWord(part.text, english) } label: {
                        label.background {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(JadePaper.gold.opacity(hovered == i ? 0.35 : 0.08))
                                .strokeBorder(JadePaper.red.opacity(hovered == i ? 0.85 : 0.33))
                        }.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { inside in hovered = inside ? i : nil }
                } else { label }
            }
        }
        .onChange(of: active) { hovered = nil }
    }
}

/// Use the same wrapping with and without Command so targets never move under the pointer.
private struct WordWrap: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width ?? .infinity, subviews)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        _ = arrange(bounds.width, subviews, origin: bounds.origin)
    }

    private func arrange(_ width: CGFloat, _ views: Subviews, origin: CGPoint? = nil) -> CGSize {
        var x: CGFloat = 0, y: CGFloat = 0, height: CGFloat = 0, used: CGFloat = 0
        for view in views {
            let size = view.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
            if x > 0 && x + size.width > width {
                y += height + 2
                x = 0
                height = 0
            }
            if let origin {
                view.place(at: CGPoint(x: origin.x + x, y: origin.y + y), proposal: ProposedViewSize(size))
            }
            x += size.width
            used = max(used, x)
            height = max(height, size.height)
        }
        return CGSize(width: used, height: y + height)
    }
}
