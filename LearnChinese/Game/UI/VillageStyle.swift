//
//  VillageStyle.swift
//  LearnChinese
//
//  The look of the village game: ink, lacquer, parchment and a red seal.
//

import SwiftUI

enum VillageStyle {
    static let ink = Color(red: 0.11, green: 0.075, blue: 0.06)
    static let lacquer = Color(red: 0.21, green: 0.13, blue: 0.09)
    static let wood = Color(red: 0.36, green: 0.23, blue: 0.15)
    static let parchment = Color(red: 0.96, green: 0.91, blue: 0.78)
    static let parchmentShade = Color(red: 0.90, green: 0.82, blue: 0.65)
    static let vermilion = Color(red: 0.72, green: 0.25, blue: 0.17)
    static let gold = Color(red: 0.88, green: 0.66, blue: 0.23)
    static let jade = Color(red: 0.24, green: 0.47, blue: 0.38)
    static let text = Color(red: 0.17, green: 0.11, blue: 0.08)
    static let fadedText = Color(red: 0.45, green: 0.36, blue: 0.27)

    static func hanzi(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight)
    }

    static func latin(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func feedback(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}

/// Pixel art from the app bundle, scaled without smoothing.
struct VillagePixelImage: View {
    let name: String

    var body: some View {
        if let image = UIImage(named: name) {
            Image(uiImage: image)
                .interpolation(.none)
                .resizable()
        } else {
            Color.clear
        }
    }
}

/// A sheet of parchment with an inked double border.
struct VillagePanel: ViewModifier {
    var fill = VillageStyle.parchment
    var radius: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
                    .overlay {
                        RoundedRectangle(cornerRadius: radius - 4, style: .continuous)
                            .strokeBorder(VillageStyle.wood.opacity(0.35), lineWidth: 1)
                            .padding(4)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(VillageStyle.ink, lineWidth: 2)
                    }
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
            }
    }
}

extension View {
    func villagePanel(fill: Color = VillageStyle.parchment, radius: CGFloat = 14) -> some View {
        modifier(VillagePanel(fill: fill, radius: radius))
    }
}

/// A chunky button that sinks when pressed.
struct VillageButtonStyle: ButtonStyle {
    enum Kind {
        case primary, secondary, quiet
    }

    var kind = Kind.primary

    func makeBody(configuration: Configuration) -> some View {
        let fill: Color = switch kind {
        case .primary: VillageStyle.vermilion
        case .secondary: VillageStyle.parchmentShade
        case .quiet: VillageStyle.lacquer
        }
        let label: Color = kind == .secondary ? VillageStyle.text : VillageStyle.parchment
        let depth: CGFloat = configuration.isPressed ? 0 : 3

        configuration.label
            .foregroundStyle(label)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .frame(minHeight: 44)
            .background {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(VillageStyle.ink)
                    .offset(y: 3)
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(fill)
                    .overlay {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(VillageStyle.ink, lineWidth: 1.5)
                    }
                    .offset(y: 3 - depth)
            }
            .offset(y: 3 - depth)
            .padding(.bottom, 3)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// Lays words out left to right and wraps them, with every row aligned on its bottom edge
/// so pinyin above the characters never pushes neighbors out of line.
struct VillageFlow: Layout {
    var spacing: CGFloat = 2
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(for: subviews, width: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(for: subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.range {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y + row.height - size.height), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var range: Range<Int>
        var width: CGFloat
        var height: CGFloat
    }

    private func rows(for subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var start = 0
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0

        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = rowWidth == 0 ? size.width : rowWidth + spacing + size.width
            if needed > width, rowWidth > 0 {
                rows.append(Row(range: start..<index, width: rowWidth, height: rowHeight))
                start = index
                rowWidth = size.width
                rowHeight = size.height
            } else {
                rowWidth = needed
                rowHeight = max(rowHeight, size.height)
            }
        }
        if start < subviews.count {
            rows.append(Row(range: start..<subviews.count, width: rowWidth, height: rowHeight))
        }
        return rows
    }
}

/// Chinese text with pinyin over each word. Vocabulary the game teaches is underlined and can be tapped.
struct VillageChineseText: View {
    let text: String
    var size: CGFloat = 21
    var showsPinyin = true
    /// How many words are visible, for typing a line out; nil shows everything.
    var revealed: Int?
    var color = VillageStyle.text
    var onTapWord: ((VillageWord) -> Void)?

    var body: some View {
        let tokens = VillagePinyin.tokens(for: text)
        VillageFlow(spacing: showsPinyin ? 3 : 0, lineSpacing: showsPinyin ? 5 : 3) {
            ForEach(tokens) { token in
                tokenView(token)
                    .opacity(revealed.map { token.id < $0 ? 1 : 0 } ?? 1)
            }
        }
    }

    @ViewBuilder
    private func tokenView(_ token: VillageToken) -> some View {
        let column = VStack(spacing: 0) {
            if showsPinyin {
                Text(token.pinyin.isEmpty ? " " : token.pinyin)
                    .font(VillageStyle.latin(size * 0.5))
                    .foregroundStyle(token.word == nil ? VillageStyle.fadedText : VillageStyle.vermilion)
                    .lineLimit(1)
                    .fixedSize()
            }
            Text(token.text)
                .font(VillageStyle.hanzi(size))
                .foregroundStyle(color)
                .lineLimit(1)
                .fixedSize()
                .overlay(alignment: .bottom) {
                    if token.word != nil {
                        Rectangle()
                            .fill(VillageStyle.gold)
                            .frame(height: 2)
                            .offset(y: 2)
                    }
                }
        }

        if let word = token.word, let onTapWord {
            column
                .contentShape(Rectangle())
                .onTapGesture { onTapWord(word) }
        } else {
            column
        }
    }
}
