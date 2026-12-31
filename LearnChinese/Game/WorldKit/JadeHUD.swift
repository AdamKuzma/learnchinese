import CoreGraphics
import SwiftUI

/// Original 16px cutouts shared by the HUD and shop.
struct JadeBadge: View {
    enum Kind { case coin, satchel, journal, sun, moon }
    let kind: Kind
    var scale: CGFloat = 2

    private static let palette = [
        "x":"351d24", "b":"70342a", "c":"a34c2d", "o":"da7629",
        "g":"f5ac32", "y":"ffdb52", "h":"fff6aa", "w":"fff8dd",
        "d":"163c3b", "j":"267264", "l":"50ab7d", "m":"a6df96",
        "r":"b12f29", "v":"ff6140", "s":"7292bd", "p":"b8daf1"
    ].mapValues { JadeRenderer.color($0) }

    private var pixels: String {
        switch kind {
        case .coin: """
        ................
        .....bbbbbb.....
        ...bbhhyyygbb...
        ..bhwwhhhhyygb..
        .bhwhyyygyyygob.
        .bhhyyyhygyygob.
        bhhyyghhhgygggob
        byyyghhwhhggggob
        byyygohhhoggggcb
        bgyyggohoggggocb
        .bgyyggoggggocb.
        .boyyygggggoocb.
        ..bogyhhhyoocb..
        ...bcoooococb...
        .....bbbbbb.....
        ................
        """
        case .satchel: """
        .....xxxxxx.....
        ....xoggggox....
        ....xoxxxxox....
        ..xxxxggggxxxx..
        .xmmllllllljjjx.
        .xljjjjjjjjjjdx.
        .xjllllllljjjdx.
        xxjjjjxxxxjjjdxx
        xoxjddxygxdddxcx
        xgxdddxgoxdddxcx
        xgxxxxbrvbxxxxcx
        xoxljjjvrjjjjdox
        xcxjjjrbrvjjjdcx
        .xxddddddddddxx.
        ..xggggggggoox..
        ...xxxxxxxxxx...
        """
        case .journal: """
        ................
        ...xxxxxxxxxx...
        ..xwwwwwwhhhbx..
        .xxxxxxxxxxxxx..
        .xbxsssssspppx..
        .xcxpppppppvsx..
        .xgxphhhhhpvrx..
        .xcxphbbhhpvrx..
        .xcxphhhhhpvrx..
        .xgxpppppppvvx..
        .xcxpppppppssx..
        .xbxxxxxxxxxxx..
        .xbwwwwwvrwhbx..
        ..xxxxxxvrxxxx..
        ........v.r.....
        ................
        """
        case .sun: """
        ................
        .......yy.......
        ...y...gg...y...
        ..yg...oo...gy..
        .....oggggo.....
        ....oghhhgyo....
        ....ghhyyyyg....
        .ygoghyhhyygogy.
        .ygogyyyyyggogy.
        ....gyyyyggg....
        ....ogggggoo....
        .....oooooo.....
        ..yg...oo...gy..
        ...y...gg...y...
        .......yy.......
        ................
        """
        case .moon: """
        ................
        ......ppp.......
        ....pwww...h....
        ...pwww...hyh...
        ..pwww.....h....
        ..pwwp..........
        .pwwwp.......w..
        .pwwpp......wp..
        .pwwppp....wwp..
        .spwwppppwwwps..
        ..pwwwwwwwwpp...
        ..sppwwwwwpps...
        ...sppppppps....
        .....ssssss.....
        ................
        ................
        """
        }
    }

    var body: some View {
        Canvas { context, _ in
            context.withCGContext { cg in
                cg.setShouldAntialias(false)
                cg.scaleBy(x: scale, y: scale)
                for (y, row) in pixels.split(separator: "\n").enumerated() {
                    for (x, key) in row.enumerated() where key != "." {
                        guard let ink = Self.palette[String(key)] else { continue }
                        cg.setFillColor(ink)
                        cg.fill(CGRect(x: x, y: y, width: 1, height: 1))
                    }
                }
            }
        }.frame(width: 16 * scale, height: 16 * scale).accessibilityHidden(true)
    }
}

/// Five-bit scanlines keep the digits tabular and the small weekday letters
/// aligned on a common baseline, without relying on installed desktop fonts.
struct PixelText: View {
    let text: String
    var scale: CGFloat = 2
    var gold = false
    var truncates = false
    var dark = false
    private static let glyphs: [Character: [UInt8]] = [
        "0":[14,17,19,21,25,17,14], "1":[4,12,4,4,4,4,14], "2":[14,17,1,2,4,8,31],
        "3":[30,1,1,14,1,1,30], "4":[2,6,10,18,31,2,2], "5":[31,16,16,30,1,17,14],
        "6":[6,8,16,30,17,17,14], "7":[31,1,2,4,8,8,8], "8":[14,17,17,14,17,17,14],
        "9":[14,17,17,15,1,2,12], ":":[0,4,4,0,4,4,0],
        "A":[14,17,17,31,17,17,17], "B":[30,17,17,30,17,17,30], "C":[15,16,16,16,16,16,15],
        "D":[30,17,17,17,17,17,30], "E":[31,16,16,30,16,16,31], "F":[31,16,16,30,16,16,16],
        "G":[15,16,16,23,17,17,15], "H":[17,17,17,31,17,17,17], "I":[14,4,4,4,4,4,14],
        "J":[7,2,2,2,2,18,12], "K":[17,18,20,24,20,18,17], "L":[16,16,16,16,16,16,31],
        "M":[17,27,21,21,17,17,17], "N":[17,25,25,21,19,19,17], "O":[14,17,17,17,17,17,14],
        "P":[30,17,17,30,16,16,16], "Q":[14,17,17,17,21,18,13], "R":[30,17,17,30,20,18,17],
        "S":[15,16,16,14,1,1,30], "T":[31,4,4,4,4,4,4], "U":[17,17,17,17,17,17,14],
        "V":[17,17,17,17,17,10,4], "W":[17,17,17,21,21,21,10], "X":[17,17,10,4,10,17,17],
        "Y":[17,17,10,4,4,4,4], "Z":[31,1,2,4,8,16,31],
        "a":[0,0,14,1,15,17,15], "b":[16,16,30,17,17,17,30], "c":[0,0,15,16,16,16,15],
        "d":[1,1,15,17,17,17,15], "e":[0,0,14,17,31,16,14], "f":[6,8,30,8,8,8,8],
        "g":[0,0,15,17,17,15,1,14], "h":[16,16,30,17,17,17,17], "i":[4,0,12,4,4,4,14],
        "j":[2,0,6,2,2,2,18,12], "k":[16,16,18,20,24,20,18], "l":[12,4,4,4,4,4,14],
        "m":[0,0,26,21,21,21,21], "n":[0,0,30,17,17,17,17], "o":[0,0,14,17,17,17,14],
        "p":[0,0,30,17,17,30,16,16], "q":[0,0,15,17,17,15,1,1], "r":[0,0,22,25,16,16,16],
        "s":[0,0,15,16,14,1,30], "t":[8,8,30,8,8,9,6], "u":[0,0,17,17,17,19,13],
        "v":[0,0,17,17,17,10,4], "w":[0,0,17,17,21,21,10], "x":[0,0,17,10,4,10,17],
        "y":[0,0,17,17,17,15,1,14], "z":[0,0,31,2,4,8,31], "-":[0,0,0,31],
        ".":[0,0,0,0,0,0,4], "·":[0,0,0,4], "'":[4,4], " ":[],
        "×":[0,17,10,4,10,17], "+":[0,4,4,31,4,4], "[":[14,8,8,8,8,8,14], "]":[14,2,2,2,2,2,14]
    ]

    private var width: CGFloat {
        let columns = text.reduce(0) { $0 + (Self.glyphs[$1] == nil ? 10 : 6) }
        return CGFloat(max(0, columns - 1)) * scale
    }

    var body: some View {
        let ideal = width
        Canvas { context, size in
            // Keep Hanzi and other scripts in the system font, on the same
            // baseline as the pixel letters. Clip long names, never the clock.
            var column = 0
            var runs: [(Int, [UInt8])] = []
            for letter in text {
                let rows = Self.glyphs[letter]
                let advance = rows == nil ? 10 : 6
                let start = CGFloat(column) * scale
                if size.width < ideal && start + CGFloat(advance + 5) * scale > size.width {
                    runs.append((column, [0,0,0,0,0,0,21]))
                    break
                }
                if let rows {
                    runs.append((column, rows))
                } else {
                    let fallback = Text(String(letter)).font(.system(size: scale * 8, weight: .bold))
                        .foregroundStyle(dark ? JadePaper.wood : JadePaper.parchment)
                    context.draw(fallback, at: CGPoint(x: start, y: size.height / 2), anchor: .leading)
                }
                column += advance
            }
            context.withCGContext { cg in
                cg.setShouldAntialias(false)
                cg.scaleBy(x: scale, y: scale)
                let ink = JadeRenderer.color(dark ? "49232a" : gold ? "ffdb64" : "fff0c5")
                let shade = JadeRenderer.color(dark ? "70342a" : gold ? "ffaf37" : "edba79")
                for (offset, rows) in runs {
                    for (y, row) in rows.enumerated() {
                        cg.setFillColor(y < 5 ? ink : shade)
                        for x in 0..<5 where row & (16 >> x) != 0 {
                            cg.fill(CGRect(x: offset + x, y: y, width: 1, height: 1))
                        }
                    }
                }
            }
        }
        .frame(minWidth: truncates ? min(ideal, 10) : ideal, idealWidth: ideal, maxWidth: ideal)
        .frame(height: 8 * scale)
        .accessibilityLabel(text)
    }
}

/// Lacquer frame with stepped corners, gold inlay and a recessed face.
struct JadePlaque: View {
    var light = false
    var body: some View {
        Canvas { context, size in
            context.withCGContext { cg in
                cg.setShouldAntialias(false)
                func layer(_ inset: CGFloat, _ cut: CGFloat, _ hex: String, dy: CGFloat = 0) {
                    let r = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset).offsetBy(dx: 0, dy: dy)
                    cg.setFillColor(JadeRenderer.color(hex))
                    cg.fill(r.insetBy(dx: cut, dy: 0))
                    cg.fill(r.insetBy(dx: 0, dy: cut))
                    cg.fill(r.insetBy(dx: cut/2, dy: cut/2))
                }
                layer(0, 6, "311c23")
                layer(2, 4, "86402a")
                layer(3, 4, "efaa55", dy: -1)
                layer(5, 2, "a75530", dy: -1)
                layer(6, 2, "492325")
                layer(8, 2, light ? "f1c581" : "362028")
                cg.setFillColor(JadeRenderer.color("ffdf8b"))
                for x in [4, size.width - 7] {
                    for y in [4, size.height - 8] {
                        cg.fill(CGRect(x: x, y: y, width: 3, height: 3))
                    }
                }
            }
        }
    }
}

struct JadeCoins: View {
    let amount: Int
    var compact = false
    var body: some View {
        HStack(spacing: 4) {
            JadeBadge(kind: .coin, scale: 1.25)
            PixelText(text: String(amount), scale: 2, gold: true)
        }
        .padding(.horizontal, 10)
        .frame(height: compact ? 36 : 34)
        .background(JadePlaque())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(amount)枚金币")
    }
}

struct JadeKeycap: View {
    let key: String

    var body: some View {
        PixelText(text: key, scale: 1.5, dark: true)
            .padding(.horizontal, 5).padding(.bottom, 2)
            .frame(minWidth: 22, minHeight: 22)
            .background(JadeSurface(finish: .paper))
    }
}

struct JadeHUD: View {
    let amount: Int
    let clock: JadeClock
    let location: String
    let touch: Bool
    let openInventory: () -> Void
    let openJournal: () -> Void
    let openQuests: () -> Void
    let openCollectibles: () -> Void
    @AppStorage(JadeSpeech.muteKey) private var muted = false
    @Environment(\.displayScale) private var displayScale
    private var lettering: CGFloat { displayScale >= 2 ? 1.5 : 2 }

    private func tool(_ label: String, _ key: String, action: @escaping () -> Void,
                      @ViewBuilder icon: () -> some View) -> some View {
        Button(action: action) {
            icon()
                .frame(width: touch ? 46 : 40, height: touch ? 46 : 34)
                .background(JadePlaque(light: true))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(touch || key.isEmpty ? label : "\(label) (\(key))")
    }

    private var tools: some View {
        HStack(spacing: touch ? 3 : 6) {
            let scale: CGFloat = touch ? 2 : 1.5
            tool("背包 · Inventory", "I", action: openInventory) { JadeBadge(kind: .satchel, scale: scale) }
            tool("生词本 · Journal", "J", action: openJournal) { JadeBadge(kind: .journal, scale: scale) }
            tool("任务 · Quests", "Q", action: openQuests) { JadeQuestBadge(scale: scale) }
            tool("收藏品 · Collectibles", "C", action: openCollectibles) {
                JadeBookCover(book: .teaHouse, scale: scale)
            }
            tool(muted ? "开启角色语音" : "关闭角色语音", "", action: { muted.toggle() }) {
                Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: touch ? 19 : 16, weight: .bold))
                    .foregroundStyle(muted ? JadePaper.red : JadePaper.wood)
            }
        }
    }

    var body: some View {
        Group {
            if touch {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 3) {
                        tools
                        Spacer(minLength: 2)
                        calendar
                        #if os(iOS)
                        Spacer().frame(width: 46) // Leave world button
                        #endif
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        tools
                        calendar
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                HStack(spacing: 6) {
                    tools
                    Spacer(minLength: 2)
                    PixelText(text: location, scale: lettering, truncates: true)
                        .padding(.horizontal, 12).frame(height: 34)
                        .background(JadePlaque())
                    Spacer(minLength: 2)
                    calendar
                    JadeCoins(amount: amount)
                }
            }
        }
        .shadow(color: .black.opacity(0.35), radius: 1, y: 2)
    }

    private var calendar: some View {
        HStack(spacing: 6) {
            JadeBadge(kind: clock.period == .night ? .moon : .sun, scale: touch ? 1.5 : 1.25)
            if !touch {
                PixelText(text: clock.date, scale: lettering)
                Rectangle().fill(JadePaper.gold.opacity(0.55)).frame(width: 1, height: 14)
            }
            PixelText(text: clock.time, scale: touch ? 2 : lettering, gold: true)
        }
        .padding(.horizontal, 11).frame(height: touch ? 40 : 34)
        .background(JadePlaque())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(touch ? "\(clock.period.rawValue), \(clock.time)" : "\(clock.date), \(clock.time)")
    }
}
