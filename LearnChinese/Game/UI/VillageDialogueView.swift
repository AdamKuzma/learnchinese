//
//  VillageDialogueView.swift
//  LearnChinese
//
//  The dialogue box: who is speaking, what they say with pinyin above it, and the answers to pick from.
//

import SwiftUI

struct VillageDialogueView: View {
    @ObservedObject var game: VillageGame
    let line: VillageLine
    var choice: VillageChoice?
    /// Changes whenever a new line or question appears.
    let step: Int

    @State private var revealed = 0
    @State private var lookedUp: VillageWord?
    @State private var shaking: Int?

    private var tokenCount: Int { VillagePinyin.tokens(for: line.zh).count }
    private var isTyping: Bool { revealed < tokenCount }

    var body: some View {
        ZStack(alignment: .bottom) {
            // A tap anywhere moves the conversation on, so the box never has to be aimed at.
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(perform: handleTap)
            content
        }
    }

    private func handleTap() {
        if lookedUp != nil {
            lookedUp = nil
        } else if isTyping {
            revealed = tokenCount
        } else if choice == nil {
            VillageStyle.tap()
            game.advance()
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let lookedUp {
                VillageWordChip(word: lookedUp, style: .lookup) {
                    game.speak(lookedUp.hanzi)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if !game.session.fresh.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(game.session.fresh) { word in
                            VillageWordChip(word: word, style: .new) {
                                game.speak(word.hanzi)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            panel
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
        .frame(maxWidth: 600)
        .animation(.easeOut(duration: 0.18), value: lookedUp)
        .task(id: step) {
            lookedUp = nil
            revealed = 0
            let count = tokenCount
            for shown in 1...max(1, count) {
                try? await Task.sleep(for: .milliseconds(55))
                if Task.isCancelled { return }
                revealed = max(revealed, shown)
            }
        }
    }

    private var panel: some View {
        // With pinyin, a translation and three answers, a question can outgrow a phone held sideways; then it scrolls.
        ViewThatFits(in: .vertical) {
            panelContent
            ScrollView {
                panelContent
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, choice == nil ? 8 : 14)
        .villagePanel()
        .contentShape(Rectangle())
        .onTapGesture(perform: handleTap)
    }

    private var panelContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            VillageChineseText(
                text: line.zh,
                size: line.speaker == .narrator ? 19 : 21,
                showsPinyin: game.showsPinyin,
                revealed: revealed,
                onTapWord: { lookedUp = lookedUp == $0 ? nil : $0 }
            )
            .frame(maxWidth: .infinity, alignment: .leading)

            if game.showsEnglish, !line.en.isEmpty {
                Text(line.en)
                    .font(VillageStyle.latin(14, weight: .regular))
                    .foregroundStyle(VillageStyle.fadedText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let choice {
                options(choice)
            } else {
                HStack {
                    Spacer()
                    VillageContinueHint(isWaiting: !isTyping)
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            if let portrait = line.speaker.portrait {
                VillagePixelImage(name: portrait)
                    .frame(width: 52, height: 52)
                    .background(VillageStyle.parchmentShade)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(VillageStyle.ink, lineWidth: 1.5)
                    }

                VStack(alignment: .leading, spacing: 1) {
                    Text(line.speaker.name)
                        .font(VillageStyle.hanzi(17, weight: .bold))
                        .foregroundStyle(VillageStyle.vermilion)
                    Text(line.speaker.role)
                        .font(VillageStyle.latin(11))
                        .foregroundStyle(VillageStyle.fadedText)
                }
            }

            Spacer(minLength: 0)

            VillageToggleKey(label: "拼", isOn: game.showsPinyin, hint: "Pinyin") {
                game.showsPinyin.toggle()
            }
            VillageToggleKey(label: "译", isOn: game.showsEnglish, hint: "Translation") {
                game.showsEnglish.toggle()
            }
            Button {
                game.speak(line.zh, as: line.speaker)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(VillageStyle.text)
                    .frame(width: 32, height: 32)
                    .background(VillageStyle.parchmentShade, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(VillageStyle.ink.opacity(0.7), lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Say it again")
        }
    }

    private func options(_ choice: VillageChoice) -> some View {
        VStack(spacing: 7) {
            ForEach(Array(choice.options.enumerated()), id: \.offset) { index, option in
                let isClosed = choice.closed.contains(index)
                Button {
                    pick(index, in: choice)
                } label: {
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            if option.zh.isEmpty {
                                Text(option.en)
                                    .font(VillageStyle.latin(16, weight: .semibold))
                                    .foregroundStyle(VillageStyle.text)
                            } else {
                                VillageChineseText(text: option.zh, size: 17, showsPinyin: game.showsPinyin)
                                if game.showsEnglish, !option.en.isEmpty {
                                    Text(option.en)
                                        .font(VillageStyle.latin(12, weight: .regular))
                                        .foregroundStyle(VillageStyle.fadedText)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                        }
                        Spacer(minLength: 0)
                        if isClosed {
                            Image(systemName: choice.style == .topics ? "checkmark" : "xmark")
                                .font(.system(size: 12, weight: .heavy))
                                .foregroundStyle(choice.style == .topics ? VillageStyle.jade : VillageStyle.vermilion)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                    .background(VillageStyle.parchmentShade.opacity(isClosed ? 0.35 : 1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(VillageStyle.ink.opacity(isClosed ? 0.25 : 0.8), lineWidth: 1.2)
                    }
                    .opacity(isClosed ? 0.55 : 1)
                }
                .buttonStyle(.plain)
                .disabled(isClosed)
                .modifier(VillageShake(amount: shaking == index ? 1 : 0))
            }
        }
        .opacity(isTyping ? 0.35 : 1)
        .allowsHitTesting(!isTyping)
        .animation(.easeOut(duration: 0.15), value: isTyping)
    }

    private func pick(_ index: Int, in choice: VillageChoice) {
        let option = choice.options[index]
        if choice.style == .quiz, !option.isCorrect {
            VillageStyle.feedback(.error)
            withAnimation(.linear(duration: 0.3)) { shaking = index }
            Task {
                try? await Task.sleep(for: .milliseconds(320))
                shaking = nil
                game.choose(index)
            }
            return
        }
        if choice.style == .quiz {
            VillageStyle.feedback(.success)
        } else {
            VillageStyle.tap()
        }
        game.choose(index)
    }
}

/// A small square key that switches pinyin or the translation on and off.
struct VillageToggleKey: View {
    let label: String
    let isOn: Bool
    let hint: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(VillageStyle.hanzi(14, weight: .bold))
                .foregroundStyle(isOn ? VillageStyle.parchment : VillageStyle.text)
                .frame(width: 32, height: 32)
                .background(isOn ? VillageStyle.jade : VillageStyle.parchmentShade, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(VillageStyle.ink.opacity(0.7), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(hint)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

/// The little arrow that says "tap to go on".
struct VillageContinueHint: View {
    let isWaiting: Bool
    @State private var isDown = false

    var body: some View {
        Image(systemName: "arrowtriangle.down.fill")
            .font(.system(size: 11))
            .foregroundStyle(VillageStyle.vermilion)
            .offset(y: isDown ? 3 : 0)
            .opacity(isWaiting ? 1 : 0)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) {
                    isDown = true
                }
            }
    }
}

/// A word with its pinyin and meaning, shown when it is first met or tapped.
struct VillageWordChip: View {
    enum Style {
        case new, lookup
    }

    let word: VillageWord
    let style: Style
    let onSpeak: () -> Void

    var body: some View {
        Button(action: onSpeak) {
            HStack(spacing: 8) {
                if style == .new {
                    Text("新词")
                        .font(VillageStyle.hanzi(10, weight: .bold))
                        .foregroundStyle(VillageStyle.parchment)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(VillageStyle.vermilion, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
                Text(word.hanzi)
                    .font(VillageStyle.hanzi(style == .new ? 16 : 20, weight: .bold))
                    .foregroundStyle(VillageStyle.text)
                VStack(alignment: .leading, spacing: 0) {
                    Text(word.pinyin)
                        .font(VillageStyle.latin(12, weight: .semibold))
                        .foregroundStyle(VillageStyle.vermilion)
                    Text(word.english)
                        .font(VillageStyle.latin(12))
                        .foregroundStyle(VillageStyle.fadedText)
                }
                if style == .lookup {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(VillageStyle.text)
                        .padding(.leading, 4)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(VillageStyle.parchment, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(style == .new ? VillageStyle.gold : VillageStyle.ink, lineWidth: 1.5)
            }
        }
        .buttonStyle(.plain)
    }
}

struct VillageShake: GeometryEffect {
    var amount: CGFloat

    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 7 * sin(amount * .pi * 5), y: 0))
    }
}
