import CoreGraphics
import SwiftUI

struct JadeQuestLog: View {
    let quest: JadeQuest
    let journal: JadeJournal
    @Binding var detail: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if detail {
                heading
                JadeWordLine(text: "小屋空了很久，院子里长满了草。把这间旧屋收拾好，在安吉安顿下来。", size: 16)
                section("进度") {
                    let steps = quest.tracker
                    ForEach(steps.indices, id: \.self) { index in
                        let done = quest.complete || index < steps.count - 1
                        HStack(alignment: .top, spacing: 8) {
                            if done {
                                check
                            } else {
                                JadeMark(kind: .next, size: 16).foregroundStyle(JadePaper.red)
                            }
                            JadeWordLine(text: steps[index], size: 16)
                        }
                        if index == 1 {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))], alignment: .leading) {
                                ForEach(JadeQuest.problems.keys.sorted(), id: \.self) { name in
                                    HStack(spacing: 5) {
                                        if quest.inspected.contains(name) {
                                            check
                                        } else {
                                            Image(systemName: "square").opacity(0.5)
                                        }
                                        JadeWordLine(text: name, size: 15)
                                    }
                                }
                            }
                        }
                    }
                }
                section("奖励") {
                    HStack(spacing: 6) {
                        JadeBadge(kind: .coin, scale: 1.25)
                        JadeWordLine(text: "100金币、100经验、盆栽", size: 16)
                    }
                    HStack(spacing: 6) {
                        JadeBookCover(book: .teaHouse, scale: 1.5)
                        JadeWordLine(text: "收藏品：《\(JadeBook.teaHouse.title)》", size: 16)
                    }
                    HStack(spacing: 6) {
                        JadeMark(kind: .sprout, size: 20)
                        JadeWordLine(text: "解锁园艺，可以和王梅交易。", size: 16)
                    }
                }
                vocabulary
                if !quest.notes.isEmpty {
                    section("对话记录") {
                        ForEach(quest.notes, id: \.self) { key in
                            JadeWordLine(text: JadeQuestScript.line(key).text, size: 15)
                        }
                    }
                }
            } else {
                control(.paper, action: { detail = true }) {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            heading
                            if !quest.complete, let current = quest.tracker.last {
                                JadeWordLine(text: current, size: 15)
                            }
                        }
                        Spacer(minLength: 0)
                        JadeMark(kind: .next)
                    }
                    .padding(.vertical, 12)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(JadePaper.wood)
    }

    private var heading: some View {
        HStack(spacing: 8) {
            JadeQuestBadge(scale: 2)
            JadeWordLine(text: "安顿下来", size: 20)
            JadeWordLine(text: "主线", size: 14)
            JadeWordLine(text: quest.complete ? "已完成" : "进行中", size: 14)
                .foregroundStyle(JadePaper.red)
        }
    }

    private var vocabulary: some View {
        let saved = Set(journal.words.map(\.chinese))
        let words = JadeQuest.vocabulary
        let count = words.filter { saved.contains($0) }.count
        return section("生词  \(count)/\(words.count)") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 6)], spacing: 6) {
                ForEach(words.indices, id: \.self) { index in
                    let word = words[index]
                    let collected = saved.contains(word)
                    HStack(spacing: 5) {
                        check.opacity(collected ? 1 : 0)
                        JadeWordLine(text: index < 4 || collected ? word : "???", size: 15)
                    }
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
                    .background(JadeSurface(finish: .paper))
                }
            }
        }
    }

    private var check: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 14, weight: .heavy))
            .foregroundStyle(Color(red: 0.10, green: 0.36, blue: 0.28))
            .frame(width: 16, height: 16)
            .accessibilityLabel("已完成")
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            JadeWordLine(text: title, size: 17).foregroundStyle(JadePaper.red)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(JadeSurface(finish: .well))
    }

    // During lookup the words become buttons themselves. Keep their hit targets
    // in place and remove the enclosing action entirely.
    @ViewBuilder
    private func control<Label: View>(_ finish: JadeSurface.Finish, action: @escaping () -> Void,
                                     @ViewBuilder label: () -> Label) -> some View {
        if journal.active {
            label()
                .foregroundStyle(finish == .paper ? JadePaper.wood : JadePaper.parchment)
                .padding(.horizontal, 10)
                .padding(.bottom, 2)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(JadeSurface(finish: finish))
        } else {
            Button(action: { if !journal.active { action() } }, label: label)
                .buttonStyle(JadeButtonStyle(finish: finish))
        }
    }
}

struct JadeQuestBadge: View {
    let scale: CGFloat

    private static let palette = [
        "x": "351d24", "b": "70342a", "o": "da7629", "g": "f5ac32",
        "h": "fff6aa", "w": "fff8dd", "r": "b12f29", "v": "ff6140"
    ].mapValues { JadeRenderer.color($0) }

    private static let pixels = """
    ..xxxxxxxxxxxx..
    .xghhhhhhhhhogx.
    xxowwwwwwwwhgbxx
    xgbgggggggggobgx
    .xxxxxxxxxxxxxx.
    ...xwhhhhhhgx...
    ...xwbbbbbhgx...
    ...xwhhhhhhgx...
    ...xwbbbhhhgx...
    ...xwhhhhvrgx...
    ...xghhhvvrgx...
    .xxxxxxxxxxxxxx.
    xgbhhhhhhvrrhbgx
    xxoggggggrvrooxx
    .xxxxxxxxxxxxxx.
    .........r.r....
    """

    var body: some View {
        Canvas { context, _ in
            context.withCGContext { cg in
                cg.setShouldAntialias(false)
                cg.scaleBy(x: scale, y: scale)
                for (y, row) in Self.pixels.split(separator: "\n").enumerated() {
                    for (x, key) in row.enumerated() {
                        guard let color = Self.palette[String(key)] else { continue }
                        cg.setFillColor(color)
                        cg.fill(CGRect(x: x, y: y, width: 1, height: 1))
                    }
                }
            }
        }
        .frame(width: 16 * scale, height: 16 * scale)
        .accessibilityHidden(true)
    }
}
