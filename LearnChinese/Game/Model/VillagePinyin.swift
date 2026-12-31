//
//  VillagePinyin.swift
//  LearnChinese
//
//  Splits a line of dialogue into words and gives each one its pinyin, so the game can show
//  the reading above the characters and make the vocabulary tappable.
//

import Foundation

struct VillageToken: Identifiable, Hashable {
    let id: Int
    /// The word, with any punctuation that follows it.
    var text: String
    let pinyin: String
    /// Set when this token is one of the words the game teaches.
    let word: VillageWord?
}

enum VillagePinyin {
    private static var cache: [String: [VillageToken]] = [:]

    static func tokens(for text: String) -> [VillageToken] {
        if let tokens = cache[text] { return tokens }
        let tokens = tokenize(text)
        cache[text] = tokens
        return tokens
    }

    /// The whole line as pinyin, for checking readings.
    static func reading(of text: String) -> String {
        tokens(for: text).map(\.pinyin).filter { !$0.isEmpty }.joined(separator: " ")
    }

    private static func tokenize(_ text: String) -> [VillageToken] {
        let characters = Array(text)
        var pieces: [(text: String, pinyin: String, word: VillageWord?)] = []
        var loose = ""

        func flushLoose() {
            guard !loose.isEmpty else { return }
            for segment in ChineseWordSegmenter.segment(loose) {
                split(segment.hanzi, into: &pieces)
            }
            loose = ""
        }

        var index = 0
        while index < characters.count {
            if let word = VillageVocabulary.word(in: characters, at: index) {
                flushLoose()
                pieces.append((word.hanzi, word.pinyin, word))
                index += word.hanzi.count
            } else if let phrase = phrase(in: characters, at: index) {
                flushLoose()
                pieces.append((phrase.text, phrase.pinyin, nil))
                index += phrase.text.count
            } else {
                loose.append(characters[index])
                index += 1
            }
        }
        flushLoose()

        // Punctuation rides along with the word before it, so a line never starts with a comma.
        var tokens: [VillageToken] = []
        for piece in pieces {
            let isWord = piece.text.contains(where: \.isCJK) || piece.text.contains(where: \.isNumber) || piece.text.contains(where: \.isLetter)
            if !isWord, let last = tokens.indices.last, !Self.opening.contains(piece.text.first ?? " ") {
                tokens[last].text += piece.text
            } else if let last = tokens.indices.last, let end = tokens[last].text.last, Self.opening.contains(end), tokens[last].pinyin.isEmpty {
                // An opening bracket or quote attaches to the word after it instead.
                tokens[last] = VillageToken(id: tokens[last].id, text: tokens[last].text + piece.text, pinyin: piece.pinyin, word: piece.word)
            } else {
                tokens.append(VillageToken(id: tokens.count, text: piece.text, pinyin: piece.pinyin, word: piece.word))
            }
        }
        return tokens
    }

    private static let opening: Set<Character> = ["“", "《", "（", "(", "‘"]

    /// Breaks a segment into runs of Chinese and runs of everything else, and reads the Chinese.
    private static func split(_ segment: String, into pieces: inout [(text: String, pinyin: String, word: VillageWord?)]) {
        var run = ""
        var runIsChinese = false

        func flush() {
            guard !run.isEmpty else { return }
            pieces.append((run, runIsChinese ? read(run) : "", nil))
            run = ""
        }

        for character in segment {
            if character.isWhitespace {
                flush()
                continue
            }
            let isChinese = character.isCJK
            let isDelimiter = !isChinese && !character.isNumber && !character.isLetter
            if isChinese != runIsChinese || isDelimiter {
                flush()
            }
            runIsChinese = isChinese
            run.append(character)
            if isDelimiter {
                flush()
            }
        }
        flush()
    }

    // MARK: - Readings

    private static func read(_ hanzi: String) -> String {
        if let known = readings[hanzi] { return known }
        // A character on its own gets its everyday sound; the dictionary lists rarer ones first.
        if hanzi.count == 1 { return transliterate(hanzi) }
        if let listed = HSKCatalog.bundled.vocab(for: hanzi)?.pinyin, !listed.isEmpty {
            return listed.replacingOccurrences(of: " ", with: "")
        }
        // Unknown compounds are read one character at a time, so single-character fixes still apply.
        return hanzi.map { character in
            readings[String(character)] ?? transliterate(String(character))
        }.joined()
    }

    private static func transliterate(_ hanzi: String) -> String {
        let mutable = NSMutableString(string: hanzi)
        CFStringTransform(mutable, nil, kCFStringTransformMandarinLatin, false)
        return (mutable as String).lowercased().replacingOccurrences(of: " ", with: "")
    }

    private static let longestPhrase = readings.keys.map(\.count).max() ?? 1

    private static func phrase(in characters: [Character], at index: Int) -> (text: String, pinyin: String)? {
        var length = min(longestPhrase, characters.count - index)
        while length > 1 {
            let candidate = String(characters[index..<index + length])
            if let pinyin = readings[candidate] {
                return (candidate, pinyin)
            }
            length -= 1
        }
        return nil
    }

    /// Readings the dictionary and the system get wrong or leave toneless: names, neutral tones and
    /// characters with more than one sound. Phrases here are also kept together as one word.
    private static let readings: [String: String] = [
        // Names and places
        "小李": "Xiǎo Lǐ", "王叔": "Wáng shū", "老王": "Lǎo Wáng", "林女士": "Lín nǚshì", "王先生": "Wáng xiānsheng",
        "张奶奶": "Zhāng nǎinai", "陈师傅": "Chén shīfu", "刘师傅": "Liú shīfu", "青瓦路": "Qīngwǎ Lù", "青瓦": "Qīngwǎ",
        "公寓": "gōngyù", "布告栏": "bùgàolán", "广告": "guǎnggào", "家具店": "jiājùdiàn", "社区花园": "shèqū huāyuán",
        "花园": "huāyuán", "红灯笼": "hóng dēnglong", "地铁站": "dìtiězhàn", "地铁": "dìtiě", "菜市场": "càishìchǎng",
        "超市": "chāoshì", "保安": "bǎo'ān", "太极": "tàijí", "平方米": "píngfāngmǐ",
        // Neutral tones
        "什么": "shénme", "怎么": "zěnme", "怎么样": "zěnmeyàng", "这么": "zhème", "那么": "nàme", "为什么": "wèishénme",
        "时候": "shíhou", "东西": "dōngxi", "地方": "dìfang", "朋友": "péngyou", "喜欢": "xǐhuan", "告诉": "gàosu",
        "衣服": "yīfu", "认识": "rènshi", "明白": "míngbai", "漂亮": "piàoliang", "舒服": "shūfu", "便宜": "piányi",
        "觉得": "juéde", "知道": "zhīdào", "谢谢": "xièxie", "奶奶": "nǎinai", "爷爷": "yéye", "师傅": "shīfu",
        "先生": "xiānsheng", "钥匙": "yàoshi", "窗户": "chuānghu", "口袋": "kǒudai", "箱子": "xiāngzi", "结实": "jiēshi",
        "意思": "yìsi", "不好意思": "bù hǎoyìsi", "没关系": "méi guānxi", "对不起": "duìbuqǐ", "还是": "háishi",
        "事情": "shìqing", "我们": "wǒmen", "你们": "nǐmen", "他们": "tāmen", "邻居们": "línjūmen", "年轻人": "niánqīngrén",
        "看看": "kànkan", "问问": "wènwen", "想想": "xiǎngxiang", "聊聊": "liáoliao", "说说": "shuōshuo", "考考": "kǎokao",
        "坐坐": "zuòzuo", "走一走": "zǒu yi zǒu", "看了看": "kàn le kàn", "一下": "yīxià", "一点儿": "yīdiǎnr",
        "有点儿": "yǒudiǎnr", "差点儿": "chàdiǎnr", "一会儿": "yīhuìr", "这儿": "zhèr", "那儿": "nàr", "哪儿": "nǎr",
        // More than one sound
        "还": "hái", "还给": "huán gěi", "还有": "hái yǒu", "还要": "hái yào", "还没": "hái méi", "还能": "hái néng",
        "还在": "hái zài", "还不": "hái bù", "都": "dōu", "得": "de", "我得": "wǒ děi", "洗得": "xǐ de", "住得": "zhù de",
        "写得": "xiě de", "放得": "fàng de", "用得": "yòng de", "说得": "shuō de", "保持得": "bǎochí de", "决定得": "juédìng de",
        "了": "le", "了解": "liǎojiě", "着": "zhe", "着急": "zháojí", "写着": "xiězhe", "贴着": "tiēzhe", "地": "de",
        "地上": "dìshang", "行": "xíng", "就行": "jiù xíng", "不行": "bù xíng", "长": "cháng", "重要": "zhòngyào",
        "只": "zhǐ", "只有": "zhǐyǒu", "只能": "zhǐ néng", "因为": "yīnwèi", "朝南": "cháo nán", "午觉": "wǔjiào",
        "教": "jiāo", "应该": "yīnggāi", "当然": "dāngrán", "大家": "dàjiā", "没": "méi", "没有": "méiyǒu", "少": "shǎo",
        "好": "hǎo", "乘以": "chéngyǐ", "弄丢": "nòngdiū", "一共": "yīgòng", "一起": "yīqǐ", "一定": "yīdìng",
        "一样": "yīyàng", "要": "yào", "为": "wèi", "和": "hé", "会": "huì", "种": "zhǒng", "看": "kàn", "给": "gěi",
        "把": "bǎ", "数": "shǔ", "间": "jiān", "套": "tào", "号": "hào", "元": "yuán", "家": "jiā", "空": "kōng",
        "打电话": "dǎ diànhuà", "聊天": "liáotiān", "灰尘": "huīchén", "报纸": "bàozhǐ", "眼镜": "yǎnjìng", "茶杯": "chábēi",
        "下棋": "xiàqí", "新面孔": "xīn miànkǒng", "好眼光": "hǎo yǎnguāng", "欢迎光临": "huānyíng guānglín",
        // Sounds people make
        "吗": "ma", "呢": "ne", "吧": "ba", "啊": "a", "嘛": "ma", "呀": "ya", "哦": "ò", "哟": "yō", "嗯": "ǹg",
        "哎": "āi", "哎呀": "āiyā", "哎哟": "āiyō", "哈哈": "hāhā", "哈哈哈": "hāhāhā", "嘘": "xū", "哇": "wā",
        "咚咚咚": "dōng dōng dōng", "好嘞": "hǎo lei", "的": "de", "们": "men", "个": "gè", "不": "bù", "一": "yī",
        // Everyday sounds of common characters
        "上": "shàng", "说": "shuō", "几": "jǐ", "更": "gèng", "离": "lí", "那": "nà", "过": "guò", "累": "lèi",
        "打": "dǎ", "张": "zhāng", "说过": "shuō guo", "丢过": "diū guo", "姓王": "xìng Wáng", "姓林": "xìng Lín",
        "这个": "zhège", "哪个": "nǎge", "不过": "bùguò", "能不能": "néng bu néng", "好不好": "hǎo bu hǎo",
        "对对对": "duì duì duì", "刚才": "gāngcái", "的话": "dehuà", "每月": "měi yuè", "每天": "měi tiān", "他人好": "tā rén hǎo",
        "十分钟": "shí fēnzhōng",
        // Numbers
        "一百": "yībǎi", "两百": "liǎngbǎi", "三百": "sānbǎi", "四百": "sìbǎi", "一千": "yīqiān",
        "两百五十": "liǎngbǎi wǔshí", "一千零五十": "yīqiān líng wǔshí"
    ]
}
