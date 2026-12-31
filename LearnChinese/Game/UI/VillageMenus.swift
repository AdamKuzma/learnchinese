//
//  VillageMenus.swift
//  LearnChinese
//
//  The screens behind the buttons at the top: the quest log, the word journal and the pause menu.
//

import SwiftUI

/// The frame every menu shares: a title bar with a close button over a scrolling parchment page.
struct VillageMenuFrame<Content: View>: View {
    let title: String
    let subtitle: String
    let onClose: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(VillageStyle.hanzi(20, weight: .heavy))
                        .foregroundStyle(VillageStyle.parchment)
                    Text(subtitle)
                        .font(VillageStyle.latin(12))
                        .foregroundStyle(VillageStyle.parchment.opacity(0.7))
                }
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(VillageStyle.parchment)
                        .frame(width: 36, height: 36)
                        .background(VillageStyle.vermilion, in: Circle())
                        .overlay { Circle().strokeBorder(VillageStyle.ink, lineWidth: 1.5) }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(VillageStyle.lacquer)

            ScrollView {
                content
                    .padding(16)
                    .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(VillageStyle.parchment)
        }
        .frame(maxWidth: 560)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(VillageStyle.ink, lineWidth: 2)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 24)
    }
}

// MARK: - Quest log

struct VillageQuestLogView: View {
    @ObservedObject var game: VillageGame
    let onClose: () -> Void

    var body: some View {
        let state = game.state
        VillageMenuFrame(title: "任务", subtitle: "Quests", onClose: onClose) {
            VStack(spacing: 10) {
                ForEach(VillageQuests.all) { quest in
                    if quest.number < state.quest {
                        finished(quest, stars: state.stars(for: quest.number))
                    } else if quest.number == state.quest {
                        current(quest, state: state)
                    } else {
                        upcoming(quest)
                    }
                }
            }
        }
    }

    private func badge(_ number: Int, fill: Color, text: Color) -> some View {
        Text("\(number)")
            .font(VillageStyle.latin(14, weight: .heavy))
            .foregroundStyle(text)
            .frame(width: 28, height: 28)
            .background(fill, in: Circle())
            .overlay { Circle().strokeBorder(VillageStyle.ink.opacity(0.6), lineWidth: 1) }
    }

    private func titles(_ quest: VillageQuest, faded: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(quest.zh)
                .font(VillageStyle.hanzi(17, weight: .bold))
                .foregroundStyle(faded ? VillageStyle.fadedText : VillageStyle.text)
            Text(quest.en)
                .font(VillageStyle.latin(12))
                .foregroundStyle(VillageStyle.fadedText)
        }
    }

    private func finished(_ quest: VillageQuest, stars: Int) -> some View {
        HStack(spacing: 10) {
            badge(quest.number, fill: VillageStyle.jade, text: VillageStyle.parchment)
            titles(quest)
            Spacer()
            HStack(spacing: 1) {
                ForEach(0..<3, id: \.self) { index in
                    Image(systemName: index < stars ? "star.fill" : "star")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(index < stars ? VillageStyle.gold : VillageStyle.fadedText.opacity(0.5))
                }
            }
        }
        .padding(12)
        .background(VillageStyle.parchmentShade.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func current(_ quest: VillageQuest, state: VillageState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                badge(quest.number, fill: VillageStyle.vermilion, text: VillageStyle.parchment)
                titles(quest)
                Spacer()
            }
            Text(quest.summary)
                .font(VillageStyle.latin(13, weight: .regular))
                .foregroundStyle(VillageStyle.fadedText)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(quest.objectives) { objective in
                    VillageObjectiveRow(objective: objective, state: state, showsPinyin: game.showsPinyin)
                }
            }

            HStack(spacing: 6) {
                ForEach(quest.words, id: \.self) { hanzi in
                    let isKnown = state.learned.contains(hanzi)
                    Button {
                        game.speak(hanzi)
                    } label: {
                        Text(hanzi)
                            .font(VillageStyle.hanzi(14, weight: .bold))
                            .foregroundStyle(isKnown ? VillageStyle.text : VillageStyle.fadedText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(isKnown ? VillageStyle.gold.opacity(0.45) : VillageStyle.parchmentShade.opacity(0.6), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(12)
        .background(VillageStyle.parchment, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(VillageStyle.vermilion, lineWidth: 2)
        }
    }

    private func upcoming(_ quest: VillageQuest) -> some View {
        HStack(spacing: 10) {
            badge(quest.number, fill: VillageStyle.parchmentShade, text: VillageStyle.fadedText)
            titles(quest, faded: true)
            Spacer()
            Image(systemName: "lock.fill")
                .font(.system(size: 12))
                .foregroundStyle(VillageStyle.fadedText.opacity(0.6))
        }
        .padding(12)
        .opacity(0.75)
    }
}

/// One step of a quest: a tick box, the step in Chinese and English, and a count when there is one.
struct VillageObjectiveRow: View {
    let objective: VillageObjective
    let state: VillageState
    var showsPinyin = false
    var isCompact = false

    var body: some View {
        let isDone = state.has(objective.flag)
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: isDone ? "checkmark.square.fill" : "square")
                .font(.system(size: isCompact ? 13 : 16, weight: .bold))
                .foregroundStyle(isDone ? VillageStyle.jade : VillageStyle.vermilion)
                .padding(.top, showsPinyin && !isCompact ? 9 : 2)

            VStack(alignment: .leading, spacing: 1) {
                if isCompact {
                    Text(objective.zh + progressText)
                        .font(VillageStyle.hanzi(14, weight: .bold))
                        .foregroundStyle(VillageStyle.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } else {
                    VillageChineseText(text: objective.zh + progressText, size: 16, showsPinyin: showsPinyin)
                }
                Text(objective.en)
                    .font(VillageStyle.latin(isCompact ? 11 : 12, weight: .regular))
                    .foregroundStyle(VillageStyle.fadedText)
                    .lineLimit(isCompact ? 1 : nil)
                    .minimumScaleFactor(0.8)
            }
            .opacity(isDone ? 0.55 : 1)
        }
    }

    private var progressText: String {
        guard let progress = VillageQuests.progress(for: objective.flag, in: state) else { return "" }
        return " \(progress.done)/\(progress.total)"
    }
}

// MARK: - Word journal

struct VillageWordJournalView: View {
    @ObservedObject var game: VillageGame
    let onClose: () -> Void

    private let columns = [GridItem(.adaptive(minimum: 148), spacing: 8)]

    var body: some View {
        let learned = Set(game.state.learned)
        let total = VillageVocabulary.all.count

        VillageMenuFrame(title: "生词本", subtitle: "Word journal · \(learned.count) of \(total) collected", onClose: onClose) {
            VStack(alignment: .leading, spacing: 16) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(VillageStyle.parchmentShade)
                        Capsule().fill(VillageStyle.jade)
                            .frame(width: max(8, proxy.size.width * CGFloat(learned.count) / CGFloat(total)))
                    }
                    .overlay { Capsule().strokeBorder(VillageStyle.ink.opacity(0.6), lineWidth: 1) }
                }
                .frame(height: 10)

                ForEach(VillageWordCategory.allCases, id: \.self) { category in
                    let words = VillageVocabulary.words(in: category)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(category.zh)
                                .font(VillageStyle.hanzi(16, weight: .heavy))
                                .foregroundStyle(VillageStyle.vermilion)
                            Text(category.en)
                                .font(VillageStyle.latin(12))
                                .foregroundStyle(VillageStyle.fadedText)
                            Spacer()
                            Text("\(words.filter { learned.contains($0.hanzi) }.count)/\(words.count)")
                                .font(VillageStyle.latin(12, weight: .bold))
                                .foregroundStyle(VillageStyle.fadedText)
                        }
                        LazyVGrid(columns: columns, spacing: 8) {
                            ForEach(words) { word in
                                tile(word, isKnown: learned.contains(word.hanzi))
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func tile(_ word: VillageWord, isKnown: Bool) -> some View {
        if isKnown {
            Button {
                game.speak(word.hanzi)
            } label: {
                VStack(alignment: .leading, spacing: 1) {
                    Text(word.pinyin)
                        .font(VillageStyle.latin(11, weight: .semibold))
                        .foregroundStyle(VillageStyle.vermilion)
                    Text(word.hanzi)
                        .font(VillageStyle.hanzi(20, weight: .bold))
                        .foregroundStyle(VillageStyle.text)
                    Text(word.english)
                        .font(VillageStyle.latin(11))
                        .foregroundStyle(VillageStyle.fadedText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(VillageStyle.parchmentShade.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(VillageStyle.ink.opacity(0.5), lineWidth: 1)
                }
            }
            .buttonStyle(.plain)
        } else {
            VStack(alignment: .leading, spacing: 1) {
                Text(" ")
                    .font(VillageStyle.latin(11, weight: .semibold))
                Text(String(repeating: "？", count: word.hanzi.count))
                    .font(VillageStyle.hanzi(20, weight: .bold))
                    .foregroundStyle(VillageStyle.fadedText.opacity(0.45))
                Text("Not found yet")
                    .font(VillageStyle.latin(11))
                    .foregroundStyle(VillageStyle.fadedText.opacity(0.6))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(VillageStyle.ink.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
        }
    }
}

// MARK: - Pause menu

struct VillagePauseView: View {
    @ObservedObject var game: VillageGame
    let onClose: () -> Void
    let onRestart: () -> Void
    let onExit: () -> Void

    @State private var isConfirmingRestart = false

    var body: some View {
        VillageMenuFrame(title: "暂停", subtitle: "Paused", onClose: onClose) {
            VStack(spacing: 14) {
                VStack(spacing: 0) {
                    toggle("拼音", "Pinyin above the characters", isOn: $game.showsPinyin)
                    divider
                    toggle("翻译", "English under each line", isOn: $game.showsEnglish)
                    divider
                    toggle("朗读", "Read lines out loud", isOn: $game.speaksAloud)
                }
                .background(VillageStyle.parchmentShade.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                Text("Walk with the joystick. Press the red button to talk or to look at things. Tap an underlined word to see what it means.")
                    .font(VillageStyle.latin(13, weight: .regular))
                    .foregroundStyle(VillageStyle.fadedText)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button(action: onClose) {
                    label("继续", "Resume")
                }
                .buttonStyle(VillageButtonStyle())

                if isConfirmingRestart {
                    VStack(spacing: 8) {
                        Text("Start again from the beginning? Your quests and collected words will be cleared.")
                            .font(VillageStyle.latin(13, weight: .regular))
                            .foregroundStyle(VillageStyle.text)
                            .multilineTextAlignment(.center)
                        HStack(spacing: 10) {
                            Button {
                                isConfirmingRestart = false
                            } label: {
                                label("不", "Keep playing")
                            }
                            .buttonStyle(VillageButtonStyle(kind: .secondary))
                            Button(action: onRestart) {
                                label("重新开始", "Start again")
                            }
                            .buttonStyle(VillageButtonStyle())
                        }
                    }
                    .padding(12)
                    .background(VillageStyle.parchmentShade.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    Button {
                        isConfirmingRestart = true
                    } label: {
                        label("重新开始", "Start again")
                    }
                    .buttonStyle(VillageButtonStyle(kind: .secondary))
                }

                Button(action: onExit) {
                    label("离开", "Back to the app")
                }
                .buttonStyle(VillageButtonStyle(kind: .quiet))
            }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(VillageStyle.ink.opacity(0.15))
            .frame(height: 1)
            .padding(.horizontal, 12)
    }

    private func toggle(_ zh: String, _ en: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 0) {
                Text(zh)
                    .font(VillageStyle.hanzi(16, weight: .bold))
                    .foregroundStyle(VillageStyle.text)
                Text(en)
                    .font(VillageStyle.latin(12))
                    .foregroundStyle(VillageStyle.fadedText)
            }
        }
        .tint(VillageStyle.jade)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private func label(_ zh: String, _ en: String) -> some View {
        HStack(spacing: 8) {
            Text(zh)
                .font(VillageStyle.hanzi(16, weight: .bold))
            Text(en)
                .font(VillageStyle.latin(13))
                .opacity(0.85)
        }
        .frame(maxWidth: .infinity)
    }
}
