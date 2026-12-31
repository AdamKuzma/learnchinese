import CoreGraphics
import Foundation
import SwiftData

struct MapExample: Equatable {
    let chinese: String
    let english: String

    /// Read on tap so even older journal snapshots can use newly saved examples.
    static func load(for hanzi: String, in context: ModelContext) throws -> [MapExample] {
        let forms = HanziNormalizer.lookupKeys(for: hanzi)
        var examples: [MapExample] = []
        func add(_ chinese: String?, _ english: String?) {
            guard examples.count < 3,
                  let chinese = chinese?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let english = english?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !english.isEmpty, forms.contains(where: { chinese.contains($0) }),
                  !examples.contains(where: { $0.chinese == chinese }) else { return }
            examples.append(MapExample(chinese: chinese, english: english))
        }

        let cards = try context.fetch(FetchDescriptor<Flashcard>(
            predicate: #Predicate { $0.hanzi.contains(hanzi) },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        ))
        for card in cards where card.cardKind == .vocabulary && HanziNormalizer.normalize(card.hanzi) == hanzi {
            for sentence in card.exampleSentences {
                add(sentence.chinese, sentence.english)
            }
            add(card.exampleChinese, card.exampleEnglish)
        }
        // A word can also occur in a different card's bilingual example.
        for form in forms where examples.count < 3 {
            let matches = try context.fetch(FetchDescriptor<Flashcard>(
                predicate: #Predicate { $0.exampleChinese?.contains(form) == true },
                sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
            ))
            for card in matches {
                add(card.exampleChinese, card.exampleEnglish)
                if examples.count == 3 { break }
            }
        }
        return examples
    }
}

@Model
final class MapJournalEntry {
    var date: Date
    var prompt: String
    var text: String
    var snapshot: Data

    init(map: WordMap, text: String, date: Date = .now) throws {
        self.date = date
        self.prompt = map.prompt
        self.text = text
        snapshot = try JSONEncoder().encode(map)
    }

    var map: WordMap? { try? JSONDecoder().decode(WordMap.self, from: snapshot) }
}

/// A value snapshot, independent of future flashcard edits and model responses.
nonisolated struct WordMap: Codable, Equatable, Sendable {
    enum Layout: String, CaseIterable, Codable, Sendable {
        case radial, leftToRight, topToBottom
    }

    struct Word: Identifiable, Codable, Equatable, Sendable {
        var id: String { hanzi }
        let hanzi: String
        let pinyin: String
        let english: String
    }

    struct Node: Identifiable, Codable, Equatable, Sendable {
        var id: String { word.hanzi }
        let word: Word
        let parent: String?
        let branch: Int
        let depth: Int
        let center: CGPoint
        let width: CGFloat
        /// Signed bow of the incoming curve. Older snapshots used only S-curves.
        let bend: CGFloat?

        var frame: CGRect {
            CGRect(x: center.x - width / 2, y: center.y - 24, width: width, height: 48)
        }
    }

    let prompt: String
    let nodes: [Node]
    // Snapshots saved before directional layouts are radial.
    let layout: Layout?
    static let root = CGRect(x: -76, y: -39, width: 152, height: 78)

    /// Expand a saved drawing for the extra lines without changing the snapshot.
    struct Bubbles {
        let showPinyin: Bool
        let showEnglish: Bool

        var hasDetails: Bool { showPinyin || showEnglish }

        func frame(for node: Node) -> CGRect {
            guard hasDetails else { return node.frame }
            let width = node.width + (showEnglish ? 32 : 20)
            let both = showPinyin && showEnglish
            let height: CGFloat = both ? 88 : 68
            let x = node.center.x * (showEnglish ? 1.24 : 1.16)
            let y = node.center.y * (both ? 1.5 : 1.3)
            return CGRect(x: x - width / 2, y: y - height / 2, width: width, height: height)
        }

        func bounds(of map: WordMap) -> CGRect {
            let mandarin = CGRect(x: -20, y: WordMap.root.minY - 30, width: 40, height: 40)
            return map.nodes.reduce(WordMap.root.union(mandarin)) { $0.union(frame(for: $1)) }
        }
    }

    private static func labelWidth(_ key: String) -> CGFloat {
        min(170, max(76, CGFloat(key.count) * 21 + 32))
    }

    @MainActor
    static func vocabulary(_ cards: [Flashcard]) -> [Word] {
        var seen = Set<String>()
        return cards.compactMap { card in
            let hanzi = HanziNormalizer.normalize(card.hanzi)
            guard card.cardKind == .vocabulary, hanzi.contains(where: \.isCJK),
                  seen.insert(hanzi).inserted else { return nil }
            return Word(hanzi: hanzi, pinyin: card.pinyin, english: card.displayEnglish)
        }
    }

    /// Each path starts at the prompt. Shared prefixes merge; an unknown or
    /// conflicting edge ends the path rather than reparenting its descendants.
    @MainActor
    init?(prompt: String, vocabulary: [Word], paths: [[String]],
          layout: Layout = Layout.allCases.randomElement() ?? .radial) {
        let saved = Dictionary(vocabulary.map { ($0.hanzi, $0) }, uniquingKeysWith: { first, _ in first })
        var children: [String: [String]] = [:]
        var parents: [String: String] = [:]
        for path in paths {
            var parent = ""
            for key in path.prefix(3) {
                guard saved[key] != nil else { break }
                if let existing = parents[key] {
                    guard existing == parent else { break }
                } else {
                    guard parents.count < 24, children[parent, default: []].count < (parent.isEmpty ? 6 : 4) else { break }
                    parents[key] = parent
                    children[parent, default: []].append(key)
                }
                parent = key
            }
        }
        guard !parents.isEmpty else { return nil }

        let centers: [String: CGPoint]
        switch layout {
        case .radial:
            centers = Self.radialCenters(children: children)
        case .leftToRight, .topToBottom:
            centers = Self.treeCenters(children: children, horizontal: layout == .leftToRight)
        }

        var placed: [Node] = []
        var bends: [CGFloat] = []
        var level = [(key: "", branch: 0)]
        for depth in 1...3 {
            var next: [(key: String, branch: Int)] = []
            for parent in level {
                for (index, key) in (children[parent.key] ?? []).enumerated() {
                    guard var word = saved[key], let center = centers[key] else { continue }
                    if word.pinyin.isEmpty {
                        word = Word(hanzi: key, pinyin: PinyinLookup.pinyin(for: key), english: word.english)
                    }
                    let branch = depth == 1 ? index : parent.branch
                    if bends.isEmpty { bends = [0, -0.10, 0.14, -0.30, 0.32].shuffled() }
                    placed.append(Node(word: word, parent: depth == 1 ? nil : parent.key,
                                       branch: branch, depth: depth, center: center,
                                       width: Self.labelWidth(key), bend: bends.removeLast()))
                    next.append((key, branch))
                }
            }
            level = next
        }
        self.prompt = prompt
        self.layout = layout
        self.nodes = placed
    }

    /// Reserve a lane for each subtree before placing its parent. Rightward
    /// maps stack lanes vertically; downward maps fan them out horizontally.
    private static func treeCenters(children: [String: [String]], horizontal: Bool) -> [String: CGPoint] {
        let gap: CGFloat = horizontal ? 36 : 28
        var spans: [String: CGFloat] = [:]
        func measure(_ key: String) -> CGFloat {
            let keys = children[key] ?? []
            let own: CGFloat = horizontal ? 48 : labelWidth(key)
            let descendants = keys.reduce(CGFloat.zero) { $0 + measure($1) } + CGFloat(max(0, keys.count - 1)) * gap
            let span = max(own, descendants)
            spans[key] = span
            return span
        }
        let roots = children[""] ?? []
        let widths = roots.map(measure)
        var centers = [String: CGPoint]()
        func place(_ key: String, across: CGFloat, edge: CGFloat, depth: Int, stagger: CGFloat) {
            let along: CGFloat
            let nextEdge: CGFloat
            if horizontal {
                let gap: CGFloat = depth == 1 ? .random(in: 64...79) : .random(in: 30...54)
                along = edge + gap + labelWidth(key) / 2
                nextEdge = along + labelWidth(key) / 2
            } else {
                // Vary each row independently, keeping staggered forks clear.
                along = 150 + CGFloat(depth - 1) * 176 + (depth > 1 ? stagger : 0) + .random(in: -9...9)
                nextEdge = 0
            }
            let cross = across + CGFloat.random(in: -7...7)
            centers[key] = horizontal ? CGPoint(x: along, y: cross) : CGPoint(x: cross, y: along)
            guard let keys = children[key] else { return }
            let total = keys.reduce(CGFloat.zero) { $0 + spans[$1, default: 0] } + CGFloat(keys.count - 1) * gap
            var cursor = across - total / 2
            for child in keys {
                let width = spans[child, default: 0]
                place(child, across: cursor + width / 2, edge: nextEdge, depth: depth + 1, stagger: stagger)
                cursor += width + gap
            }
        }

        // Stagger adjacent forks on narrow screens so their outer leaves
        // can share some horizontal space without squeezing the labels.
        let staggered = !horizontal && roots.allSatisfy { key in
            (children[key] ?? []).allSatisfy { (children[$0]?.count ?? 0) <= 1 }
        }
        let lanes = roots.indices.map { i in
            if horizontal { return widths[i] + 28 }
            return max(labelWidth(roots[i]) + gap, widths[i] + (staggered ? -24 : gap))
        }
        let evenFirst = Bool.random()
        var cursor = -lanes.reduce(0, +) / 2
        for (i, key) in roots.enumerated() {
            let stagger: CGFloat = staggered && i.isMultiple(of: 2) == evenFirst ? 88 : 0
            place(key, across: cursor + lanes[i] / 2, edge: horizontal ? root.maxX : root.maxY,
                  depth: 1, stagger: stagger)
            cursor += lanes[i]
        }
        return centers
    }

    private static func radialCenters(children: [String: [String]]) -> [String: CGPoint] {
        // Give larger subtrees more of the circle. Place one ring at a time
        // so long labels push outward without displacing the first branches.
        func weight(_ key: String) -> CGFloat {
            let sum = (children[key] ?? []).reduce(CGFloat.zero) { $0 + weight($1) }
            return max(1, sqrt(sum))
        }
        struct Sector {
            let key: String
            let center: CGPoint
            let start: CGFloat
            let arc: CGFloat
            let branch: Int
        }
        // Generate geometry once, not on redraw. Each fork inherits its
        // parent's direction but can fan out or lean to either side.
        let rotation = CGFloat.random(in: -0.18...0.18)
        // On a phone some branches open out to the sides, while others
        // grow toward the long edges with both children above/below the stem.
        let upright = children[""]?.count == 4 ? Set((0..<4).shuffled().prefix(Int.random(in: 1...3))) : []
        var ring = [Sector(key: "", center: .zero, start: -.pi / 2 + rotation, arc: 2 * .pi, branch: 0)]
        var centers: [String: CGPoint] = [:]
        var bounds = [Self.root]
        for depth in 1...3 {
            var next: [Sector] = []
            for sector in ring {
                guard let keys = children[sector.key] else { continue }
                let quadrants = depth == 1 && keys.count == 4
                let total = quadrants ? 4 : keys.reduce(CGFloat.zero) { $0 + weight($1) }
                let mirror = depth == 2 && Bool.random()
                var start = mirror ? sector.start + sector.arc : sector.start
                for (index, key) in keys.enumerated() {
                    let branch = depth == 1 ? index : sector.branch
                    let arc = sector.arc * (quadrants ? 1 : weight(key)) / total
                    let drift = min(0.15, arc * 0.16)
                    let step = mirror ? -arc : arc
                    let angle = start + step / 2 + CGFloat.random(in: -drift...drift)
                    let width = labelWidth(key)
                    let x: CGFloat
                    let y: CGFloat
                    if quadrants && upright.contains(branch) {
                        x = (cos(angle) < 0 ? -1 : 1) * .random(in: 98...146)
                        y = (sin(angle) < 0 ? -1 : 1) * .random(in: 102...136)
                    } else if depth == 1 {
                        x = cos(angle) * .random(in: 100...130)
                        y = sin(angle) * .random(in: 162...203)
                    } else if depth == 2, keys.count == 2, upright.contains(branch) {
                        let outer = (index == 0) == mirror
                        let radius = outer ? CGFloat.random(in: 186...230) : .random(in: 56...78)
                        x = sector.center.x < 0 ? -radius : radius
                        y = (sector.center.y < 0 ? -1 : 1) * .random(in: 228...310)
                    } else if depth == 3 {
                        // Let a tip turn back inwards, without growing off the sides of a phone.
                        let magnitude = min(238, max(58, abs(sector.center.x) + .random(in: -64...64)))
                        x = sector.center.x < 0 ? -magnitude : magnitude
                        y = sector.center.y + (sector.center.y < 0 ? -1 : 1) * .random(in: 96...140)
                    } else {
                        x = cos(angle) * (keys.count == 1 ? .random(in: 132...210) : .random(in: 196...235))
                        y = sin(angle) * (keys.count == 1 ? .random(in: 295...370) : .random(in: 235...290))
                    }
                    var spread: CGFloat = 1
                    var frame: CGRect
                    repeat {
                        frame = CGRect(x: x * spread - width / 2, y: y * spread - 24, width: width, height: 48)
                        spread += 0.07
                    } while bounds.contains(where: { $0.insetBy(dx: -32, dy: -36).intersects(frame) })
                    bounds.append(frame)
                    let center = CGPoint(x: frame.midX, y: frame.midY)
                    centers[key] = center
                    let span = min(arc, depth == 1 ? .random(in: 0.95...1.48) : 0.86)
                    next.append(Sector(key: key, center: center, start: angle - span / 2, arc: span, branch: branch))
                    start += step
                }
            }
            ring = next
        }
        return centers
    }
}
