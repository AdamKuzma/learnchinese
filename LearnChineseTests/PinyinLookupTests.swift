//
//  PinyinLookupTests.swift
//  LearnChineseTests
//

import Testing
@testable import LearnChinese

struct PinyinLookupTests {
    @Test func prefersHSKReadingForPolyphones() {
        #expect(PinyinLookup.pinyin(for: "银行") == "yín háng")
    }

    @Test func fallsBackToSystemTransform() {
        #expect(PinyinLookup.pinyin(for: "你好") == "nǐ hǎo")
    }

    @Test func ignoresNonChineseInput() {
        #expect(PinyinLookup.pinyin(for: "") == "")
        #expect(PinyinLookup.pinyin(for: "nihao") == "")
    }
}
