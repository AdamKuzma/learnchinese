//
//  VillageCards.swift
//  LearnChinese
//
//  Cards that take over the screen for a moment: a word on an object, a finished quest, the ending.
//

import SwiftUI

/// Shown when the player looks at something: its name in big characters.
struct VillageWordCardView: View {
    @ObservedObject var game: VillageGame
    let word: VillageWord

    var body: some View {
        let isNew = game.session.fresh.contains(word)
        VStack(spacing: 10) {
            Text(isNew ? "新词 · New word" : "\(word.category.zh) · \(word.category.en)")
                .font(VillageStyle.latin(12, weight: .bold))
                .foregroundStyle(isNew ? VillageStyle.parchment : VillageStyle.fadedText)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(isNew ? VillageStyle.vermilion : VillageStyle.parchmentShade, in: Capsule())

            Text(word.pinyin)
                .font(VillageStyle.latin(20, weight: .semibold))
                .foregroundStyle(VillageStyle.vermilion)
            Text(word.hanzi)
                .font(VillageStyle.hanzi(58, weight: .bold))
                .foregroundStyle(VillageStyle.text)
            Text(word.english)
                .font(VillageStyle.latin(18))
                .foregroundStyle(VillageStyle.fadedText)

            HStack(spacing: 10) {
                Button {
                    game.speak(word.hanzi)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 16, weight: .bold))
                }
                .buttonStyle(VillageButtonStyle(kind: .secondary))
                .accessibilityLabel("Say it")

                Button {
                    VillageStyle.tap()
                    game.advance()
                } label: {
                    Text("知道了")
                        .font(VillageStyle.hanzi(17, weight: .bold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(VillageButtonStyle())
            }
            .padding(.top, 6)
        }
        .padding(22)
        .frame(maxWidth: 300)
        .villagePanel(radius: 18)
        .padding(24)
    }
}

/// Shown when the last step of a quest is done.
struct VillageQuestCompleteView: View {
    @ObservedObject var game: VillageGame
    let quest: VillageQuest

    @State private var starsShown = 0

    var body: some View {
        VStack(spacing: 14) {
            // On a short screen the summary scrolls and the button stays put.
            ViewThatFits(in: .vertical) {
                summary
                ScrollView {
                    summary
                }
                .scrollBounceBehavior(.basedOnSize)
            }

            Button {
                VillageStyle.tap()
                game.advance()
            } label: {
                Text("继续")
                    .font(VillageStyle.hanzi(17, weight: .bold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(VillageButtonStyle())
        }
        .padding(22)
        .frame(maxWidth: 340)
        .villagePanel(radius: 18)
        .padding(20)
        .task {
            VillageStyle.feedback(.success)
            for shown in 1...3 {
                try? await Task.sleep(for: .milliseconds(220))
                withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) {
                    starsShown = shown
                }
            }
        }
    }

    private var summary: some View {
        let next = VillageQuests.quest(quest.number + 1)
        return VStack(spacing: 14) {
            VStack(spacing: 2) {
                Text("任务完成")
                    .font(VillageStyle.hanzi(26, weight: .heavy))
                    .foregroundStyle(VillageStyle.vermilion)
                Text("Quest \(quest.number) of \(VillageQuests.count) complete")
                    .font(VillageStyle.latin(13))
                    .foregroundStyle(VillageStyle.fadedText)
            }

            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    let earned = index < game.state.stars(for: quest.number)
                    Image(systemName: earned ? "star.fill" : "star")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(earned ? VillageStyle.gold : VillageStyle.fadedText.opacity(0.5))
                        .scaleEffect(index < starsShown ? 1 : 0.2)
                        .opacity(index < starsShown ? 1 : 0)
                }
            }

            VStack(spacing: 2) {
                Text(quest.zh)
                    .font(VillageStyle.hanzi(20, weight: .bold))
                    .foregroundStyle(VillageStyle.text)
                Text(quest.en)
                    .font(VillageStyle.latin(13))
                    .foregroundStyle(VillageStyle.fadedText)
            }

            VStack(spacing: 6) {
                ForEach(quest.words, id: \.self) { hanzi in
                    if let word = VillageVocabulary.word(hanzi) {
                        Button {
                            game.speak(word.hanzi)
                        } label: {
                            HStack(spacing: 10) {
                                Text(word.hanzi)
                                    .font(VillageStyle.hanzi(18, weight: .bold))
                                    .foregroundStyle(VillageStyle.text)
                                    .frame(minWidth: 58, alignment: .leading)
                                Text(word.pinyin)
                                    .font(VillageStyle.latin(13, weight: .semibold))
                                    .foregroundStyle(VillageStyle.vermilion)
                                Spacer(minLength: 4)
                                Text(word.english)
                                    .font(VillageStyle.latin(13))
                                    .foregroundStyle(VillageStyle.fadedText)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(VillageStyle.parchmentShade.opacity(0.7), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if let next {
                VStack(spacing: 2) {
                    Text("下一个任务 · Next quest")
                        .font(VillageStyle.latin(11, weight: .bold))
                        .foregroundStyle(VillageStyle.fadedText)
                    Text("\(next.zh) · \(next.en)")
                        .font(VillageStyle.hanzi(15, weight: .semibold))
                        .foregroundStyle(VillageStyle.text)
                }
                .padding(.top, 2)
            }
        }
    }
}

/// Shown once, after the landlord's visit at the end of quest ten.
struct VillageEndingView: View {
    @ObservedObject var game: VillageGame

    var body: some View {
        let state = game.state
        let apartment = state.apartment ?? .a
        let stars = (1...VillageQuests.count).map { state.stars(for: $0) }.reduce(0, +)

        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    VillagePixelImage(name: apartment == .a ? "vg_scene_apartment_a_home" : "vg_scene_apartment_b_home")
                        .aspectRatio(4.0 / 3.0, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(VillageStyle.ink, lineWidth: 2)
                        }

                    VStack(spacing: 4) {
                        Text("欢迎入住！")
                            .font(VillageStyle.hanzi(30, weight: .heavy))
                            .foregroundStyle(VillageStyle.vermilion)
                        Text("Welcome home.")
                            .font(VillageStyle.latin(15))
                            .foregroundStyle(VillageStyle.fadedText)
                    }

                    VStack(spacing: 8) {
                        summaryRow("你的家", "Your home", "\(apartment.name) · \(apartment.address)")
                        summaryRow("房租", "Rent", "每月\(state.rent)元")
                        summaryRow("生词", "Words collected", "\(state.learned.count) / \(VillageVocabulary.all.count)")
                        summaryRow("星星", "Stars", "\(stars) / \(VillageQuests.count * 3)")
                    }

                    Text("You found the ads, met the agent, viewed two apartments, asked the neighbors, negotiated, signed, furnished, got the air conditioner fixed and moved in. All in Chinese.")
                        .font(VillageStyle.latin(13, weight: .regular))
                        .foregroundStyle(VillageStyle.fadedText)
                        .multilineTextAlignment(.center)
                }
                .padding(20)
            }
            .scrollBounceBehavior(.basedOnSize)

            // The way on stays in reach however short the screen is.
            Button {
                VillageStyle.tap()
                game.advance()
            } label: {
                VStack(spacing: 0) {
                    Text("继续逛逛")
                        .font(VillageStyle.hanzi(17, weight: .bold))
                    Text("Keep exploring")
                        .font(VillageStyle.latin(11))
                        .opacity(0.85)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(VillageButtonStyle())
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
            .padding(.top, 6)
        }
        .frame(maxWidth: 380)
        .villagePanel(radius: 18)
        .padding(.horizontal, 18)
        .padding(.vertical, 40)
        .task {
            VillageStyle.feedback(.success)
        }
    }

    private func summaryRow(_ zh: String, _ en: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 0) {
                Text(zh)
                    .font(VillageStyle.hanzi(15, weight: .bold))
                    .foregroundStyle(VillageStyle.text)
                Text(en)
                    .font(VillageStyle.latin(11))
                    .foregroundStyle(VillageStyle.fadedText)
            }
            Spacer()
            Text(value)
                .font(VillageStyle.hanzi(15, weight: .semibold))
                .foregroundStyle(VillageStyle.text)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(VillageStyle.parchmentShade.opacity(0.7), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}
