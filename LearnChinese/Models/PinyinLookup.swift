//
//  PinyinLookup.swift
//  LearnChinese
//

import Foundation

enum PinyinLookup {
    /// HSK readings win over the system transform, which guesses wrong on polyphones (银行 → yín xíng).
    static func pinyin(for hanzi: String, catalog: HSKCatalog = .bundled) -> String {
        let trimmed = hanzi.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.contains(where: \.isCJK) else { return "" }

        if let known = catalogPinyin(for: trimmed, catalog: catalog) {
            return known
        }

        return ChineseWordSegmenter.segment(trimmed)
            .map { $0.hanzi.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { catalogPinyin(for: $0, catalog: catalog) ?? systemPinyin(for: $0) }
            .joined(separator: " ")
    }

    private static func catalogPinyin(for hanzi: String, catalog: HSKCatalog) -> String? {
        guard let pinyin = catalog.vocab(for: hanzi)?.pinyin, !pinyin.isEmpty else { return nil }
        return pinyin
    }

    private static func systemPinyin(for hanzi: String) -> String {
        let mutable = NSMutableString(string: hanzi)
        CFStringTransform(mutable, nil, kCFStringTransformMandarinLatin, false)
        return (mutable as String).lowercased()
    }
}
