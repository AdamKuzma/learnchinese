import Foundation

enum WordMapBuilder {
    static let minimumWords = 8
    static let maximumWords = 16

    enum Failure: Error {
        case insufficientVocabulary(missing: Int), noMatches
    }

    static func generate(
        prompt: String, cards: [Flashcard], useAI: Bool,
        select: (String, [String]) async throws -> [[String]] = { prompt, keys in
            try await OpenAIFlashcardDetailsService.shared.mapBranches(prompt: prompt, vocabulary: keys)
        }
    ) async throws -> WordMap {
        let words = WordMap.vocabulary(cards)
        guard words.count >= minimumWords else {
            throw Failure.insufficientVocabulary(missing: minimumWords - words.count)
        }
        let groups: [[String]]
        if useAI {
            var candidates = words.shuffled()
            if candidates.count > 3000 {
                let terms = keywords(prompt)
                _ = candidates.partition {
                    !prompt.contains($0.hanzi) && keywords($0.english).isDisjoint(with: terms)
                }
            }
            groups = try await select(prompt, candidates.prefix(3000).map(\.hanzi))
            try Task.checkCancellation()
        } else {
            groups = localBranches(prompt: prompt, words: words)
        }

        // Validate before making edges. Even a flat or repeated response can
        // supply useful words that would otherwise be lost to the tree limits.
        var available = Set(words.map(\.hanzi))
        let valid = groups.map { group in group.filter { available.remove($0) != nil } }
        var branches = valid.prefix(4).map { Array($0.prefix(4)) }
        while branches.count < 4 { branches.append([]) }
        var spare = valid.prefix(4).flatMap { $0.dropFirst(4) } + valid.dropFirst(4).flatMap { $0 }
        let selected = words.count - available.count
        guard selected > 0 else { throw Failure.noMatches }
        if selected < minimumWords {
            let anchors = words.filter { !available.contains($0.hanzi) }
            let extras = relatedWords(prompt: prompt, anchors: anchors, cards: cards, available: available)
            spare.append(contentsOf: extras.prefix(minimumWords - selected))
        }

        // Fill the shortest branches first, preserving the model's pairings.
        for key in spare {
            guard let i = branches.indices.min(by: { branches[$0].count < branches[$1].count }),
                  branches[i].count < 4 else { break }
            branches[i].append(key)
        }
        var paths = [[String]]()
        for group in branches {
            guard let anchor = group.first else { continue }
            if group.count <= 3 {
                paths.append([anchor])
                for child in group.dropFirst() { paths.append([anchor, child]) }
            } else {
                paths.append(Array(group.prefix(3)))
                paths.append([anchor, group[3]])
            }
        }
        guard let map = WordMap(prompt: prompt, vocabulary: words, paths: paths),
              (minimumWords...maximumWords).contains(map.nodes.count) else {
            throw Failure.noMatches
        }
        return map
    }

    /// Only used when fewer than eight valid suggestions survive validation.
    /// Examples and definitions stay on the device. Break ties in deck order.
    private static func relatedWords(prompt: String, anchors: [WordMap.Word], cards: [Flashcard],
                                     available: Set<String>) -> [String] {
        let terms = keywords(prompt)
        let related = anchors.reduce(into: Set<String>()) { $0.formUnion(keywords($1.english)) }
        let characters = Set(anchors.flatMap(\.hanzi))
        let journal = keywords("today now time later before after feel think want see hear say people place go come wait")
        var remaining = available
        var ranked = [(key: String, score: Int)]()
        for card in cards where card.cardKind == .vocabulary {
            let key = HanziNormalizer.normalize(card.hanzi)
            guard remaining.remove(key) != nil else { continue }
            let definition = keywords(card.english)
            var score = prompt.contains(key) || !definition.isDisjoint(with: terms) ? 8 : 0
            if !definition.isDisjoint(with: related) { score += 4 }
            if !characters.isDisjoint(with: key) { score += 3 }
            if let example = card.exampleEnglish, !keywords(example).isDisjoint(with: terms) { score += 3 }
            if !definition.isDisjoint(with: journal) { score += 1 }
            ranked.append((key, score))
        }
        return ranked.sorted { $0.score > $1.score }.map(\.key)
    }

    /// Offline mode uses the same hand-ordered scenes as Themes. Neighbors
    /// near a matched word are more useful than an entire broad category.
    static func localBranches(prompt: String, words: [WordMap.Word]) -> [[String]] {
        let terms = keywords(prompt)
        var anchors = [String: [Int]]()
        for theme in VocabularyThemes.all {
            if !keywords(theme.title).isDisjoint(with: terms) {
                anchors[theme.id] = [0]
            }
            for (index, key) in theme.hanzi.enumerated() where prompt.contains(key) && key.count > 1 {
                anchors[theme.id, default: []].append(index)
            }
        }
        let direct = Set(words.compactMap { word -> String? in
            guard prompt.contains(word.hanzi) || !keywords(word.english).isDisjoint(with: terms) else { return nil }
            if let theme = VocabularyThemes.theme(for: word.hanzi),
               let index = theme.hanzi.firstIndex(of: word.hanzi) {
                anchors[theme.id, default: []].append(index)
            }
            return word.hanzi
        })
        var groups = [String: [(key: String, distance: Int)]]()
        for word in words {
            let key = word.hanzi
            let theme = VocabularyThemes.theme(for: key)
            if direct.contains(key) {
                groups[theme?.id ?? key, default: []].append((key, -1))
            } else if let theme, let hits = anchors[theme.id], let index = theme.hanzi.firstIndex(of: key),
                      let distance = hits.map({ abs($0 - index) }).min(), distance <= 12 {
                groups[theme.id, default: []].append((key, distance))
            }
        }
        var branches = [[String]]()
        let ordered = groups.values.map { group in
            group.sorted { ($0.distance, $0.key) < ($1.distance, $1.key) }
        }.sorted { ($0[0].distance, $0[0].key) < ($1[0].distance, $1[0].key) }
        for group in ordered {
            let keys = group.map(\.key)
            for start in stride(from: 0, to: keys.count, by: 4) {
                branches.append(Array(keys[start...].prefix(4)))
            }
        }
        return branches
    }

    private static func keywords(_ text: String) -> Set<String> {
        let ignored: Set<String> = ["the", "and", "for", "with", "from", "that", "this", "your", "are",
                                    "was", "have", "you", "about", "around", "getting", "some", "just"]
        var result = Set<String>()
        for token in text.lowercased().split(whereSeparator: { !$0.isLetter || $0.isCJK }) {
            guard token.count > 2, !ignored.contains(String(token)) else { continue }
            result.insert(String(token))
            if token.hasSuffix("ing"), token.count > 5 { result.insert(String(token.dropLast(3))) }
            if token.hasSuffix("s"), token.count > 3 { result.insert(String(token.dropLast())) }
        }
        if !result.isDisjoint(with: ["airport", "plane", "flight", "airplane", "boarding"]) ||
            text.contains("飞机") || text.contains("机场") {
            result.formUnion(["airport", "plane", "airplane", "flight"])
        }
        return result
    }
}
