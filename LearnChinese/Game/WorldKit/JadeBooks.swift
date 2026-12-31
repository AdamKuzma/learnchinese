import CoreGraphics
import SwiftUI

enum JadeBook: String, CaseIterable, Identifiable {
    case teaHouse
    var id: Self { self }
    var title: String { "茶馆小记" }

    // Derive ownership from saved milestones, including pre-books checkpoints.
    func unlocked(in quest: JadeQuest) -> Bool {
        switch self {
        case .teaHouse: return quest.complete
        }
    }

    struct Page {
        let heading: String
        let lines: [JadeLine]
    }

    var pages: [Page] { Self.teaPages }
    private static let teaPages = [
        Page(heading: "怪不得", lines: [
            JadeLine("都中午了？怪不得我肚子叫呢。", "Dōu zhōngwǔ le? Guàibude wǒ dùzi jiào ne.",
                     "Noon already? No wonder my stomach’s growling."),
            JadeLine("刚知道原因，才明白为什么会这样。这时候可以说“怪不得”。",
                     "Gāng zhīdào yuányīn, cái míngbai wèishénme huì zhèyàng. Zhè shíhou kěyǐ shuō “guàibude”.",
                     "Use 怪不得 (“no wonder”) when you’ve just learned the reason for something you noticed earlier."),
            JadeLine("原因。怪不得＋结果。", "Yuányīn. Guàibude + jiéguǒ.",
                     "Give the reason first. After 怪不得, say what now makes sense.")
        ]),
        Page(heading: "小屋里", lines: [
            JadeLine("原来墙上有个洞，怪不得屋里这么冷！",
                     "Yuánlái qiáng shang yǒu ge dòng, guàibude wūli zhème lěng!",
                     "There’s a hole in the wall! No wonder it’s so cold in here."),
            JadeLine("这条椅子腿断了，怪不得刚才一坐下就往左倒。",
                     "Zhè tiáo yǐzi tuǐ duàn le, guàibude gāngcái yí zuòxia jiù wǎng zuǒ dǎo.",
                     "This chair leg is broken. No wonder I tipped to the left the moment I sat down.")
        ]),
        Page(heading: "茶馆里", lines: [
            JadeLine("小雨：今天的茶怎么这么香？", "Xiǎoyǔ: Jīntiān de chá zěnme zhème xiāng?",
                     "Xiaoyu: Why does the tea smell so good today?"),
            JadeLine("王梅：我加了一点儿桂花。", "Wáng Méi: Wǒ jiā le yìdiǎnr guìhuā.",
                     "Wang Mei: I added a little osmanthus."),
            JadeLine("小雨：怪不得！我还以为院子里的花开了呢。",
                     "Xiǎoyǔ: Guàibude! Wǒ hái yǐwéi yuànzi li de huā kāi le ne.",
                     "Xiaoyu: That explains it! I thought the flowers in the yard had bloomed.")
        ]),
        Page(heading: "院子里", lines: [
            JadeLine("我：怪不得地还湿着，原来昨晚下雨了。",
                     "Wǒ: Guàibude dì hái shīzhe, yuánlái zuówǎn xià yǔ le.",
                     "Me: No wonder the ground’s still wet. It rained last night, then."),
            JadeLine("王梅：没下雨。陈伯一早就来浇水了！",
                     "Wáng Méi: Méi xià yǔ. Chén Bó yì zǎo jiù lái jiāo shuǐ le!",
                     "Wang Mei: It didn’t rain. Uncle Chen came by early to water the garden!"),
            JadeLine("也可以先说结果，再用“原来”说出原因。",
                     "Yě kěyǐ xiān shuō jiéguǒ, zài yòng “yuánlái” shuōchū yuányīn.",
                     "You can also put the observation first and introduce the reason with 原来.")
        ])
    ]
}

struct JadeBookCover: View {
    let book: JadeBook
    let scale: CGFloat
    private static let tea = [
        ".xxxxxxxxxx.", "xbyyyyyyyyyx", "xbbggggggggx", "xybggggggggx",
        "xbbgggygyggx", "xbbggygygggx", "xybggggggggx", "xbbgyyyyyggx",
        "xbbgyyyyyygx", "xybggyyygggx", "xbbgyyyyyggx", "xbbggggggggx",
        "xybggggggggx", "xbbxxxxxxxxx", "xbyyyyyyyyyx", ".xxxxxxxxxx."
    ]

    var body: some View {
        Canvas { context, _ in
            let rows: [String]
            switch book { case .teaHouse: rows = Self.tea }
            context.withCGContext { cg in
                cg.setShouldAntialias(false)
                cg.scaleBy(x: scale, y: scale)
                for (key, hex) in [("x" as Character,"351d24"), ("b","174649"), ("g","28756c"), ("y","ffe199")] {
                    cg.setFillColor(JadeRenderer.color(hex))
                    for (y, row) in rows.enumerated() {
                        for (x, pixel) in row.enumerated() where pixel == key {
                            cg.fill(CGRect(x: x, y: y, width: 1, height: 1))
                        }
                    }
                }
            }
        }
        .frame(width: 12 * scale, height: 16 * scale)
        .accessibilityHidden(true)
    }
}

struct JadeBooks: View {
    let panel: JadePlayPanel
    let quest: JadeQuest
    let pinyin: Bool
    let english: Bool
    let back: () -> Void
    @Environment(JadeJournal.self) private var journal: JadeJournal?

    var body: some View {
        let owned = JadeBook.allCases.filter { $0.unlocked(in: quest) }
        if let book = panel.reading, owned.contains(book) {
            let page = book.pages[panel.page]
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 12) {
                        JadeBookCover(book: book, scale: 3)
                        JadeWordLine(text: book.title, size: 20)
                    }
                    Divider()
                    JadeWordLine(text: page.heading, size: 23).foregroundStyle(JadePaper.red)
                    ForEach(page.lines) { line in
                        JadePhrase(line: line, size: 18, pinyin: pinyin, english: english)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(panel.page)
            .background(JadeSurface(finish: .paper))
            HStack {
                Button("上一页") { panel.turnPage(-1) }.disabled(panel.page == 0)
                Text("\(panel.page + 1) / \(book.pages.count)").monospacedDigit().fixedSize()
                Button("下一页") { panel.turnPage(1) }.disabled(panel.page == book.pages.count - 1)
            }.buttonStyle(JadeButtonStyle(finish: .jade))
            Button("返回书架", action: back).buttonStyle(JadeButtonStyle(finish: .walnut))
                .keyboardShortcut(.cancelAction)
        } else if panel.showingBooks {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    JadeWordLine(text: "书籍", size: 18)
                    if owned.isEmpty {
                        JadeWordLine(text: "还没有书。", size: 16)
                    }
                    ForEach(owned) { book in
                        if journal?.active == true {
                            row(book)
                        } else {
                            Button { panel.reading = book } label: { row(book) }
                                .buttonStyle(JadeButtonStyle(finish: .paper))
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
            }
            Button("返回", action: back).buttonStyle(JadeButtonStyle(finish: .walnut))
                .keyboardShortcut(.cancelAction)
        } else {
            ScrollView {
                let tile = HStack(spacing: 16) {
                    JadeBookCover(book: .teaHouse, scale: 3)
                    JadeWordLine(text: "书籍", size: 19)
                    Spacer()
                    Text("\(owned.count)/\(JadeBook.allCases.count)").monospacedDigit()
                    JadeMark(kind: .next)
                }.padding(10)
                if journal?.active == true {
                    tile.background(JadeSurface(finish: .paper))
                } else {
                    Button { panel.showingBooks = true } label: { tile }
                        .buttonStyle(JadeButtonStyle(finish: .paper))
                }
            }
        }
    }

    private func row(_ book: JadeBook) -> some View {
        HStack(spacing: 16) {
            JadeBookCover(book: book, scale: 4)
            JadeWordLine(text: book.title, size: 19)
            Spacer()
            JadeMark(kind: .next)
        }.padding(10)
    }
}
