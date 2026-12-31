//
//  VillageDocumentView.swift
//  LearnChinese
//
//  Paper the player reads up close: the rental ads, the tenant rules, and the contract they sign.
//

import SwiftUI

struct VillageDocumentView: View {
    @ObservedObject var game: VillageGame
    let document: VillageDocument

    @State private var lookedUp: VillageWord?
    @State private var isSigned = false

    private var isSigning: Bool {
        if case .contract(let signing) = document { return signing }
        return false
    }

    var body: some View {
        let paper = VillageDocuments.paper(for: document, in: game.state)

        VStack(spacing: 0) {
            header(paper)

            ScrollView {
                VStack(spacing: 14) {
                    ForEach(Array(paper.sheets.enumerated()), id: \.element.id) { index, sheet in
                        sheetView(sheet, tilt: paper.sheets.count > 1 ? (index.isMultiple(of: 2) ? -0.8 : 0.9) : 0)
                    }
                    if isSigning {
                        signatureBlock
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(isSigning ? .bottom : .top)

            footer
        }
        .frame(maxWidth: 560)
        .background(VillageStyle.wood)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(VillageStyle.ink, lineWidth: 2)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 24)
        .animation(.easeOut(duration: 0.18), value: lookedUp)
    }

    private func header(_ paper: VillagePaper) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(paper.title)
                    .font(VillageStyle.hanzi(20, weight: .heavy))
                    .foregroundStyle(VillageStyle.parchment)
                Text(paper.titleEnglish)
                    .font(VillageStyle.latin(12))
                    .foregroundStyle(VillageStyle.parchment.opacity(0.7))
            }
            Spacer()
            VillageToggleKey(label: "拼", isOn: game.showsPinyin, hint: "Pinyin") {
                game.showsPinyin.toggle()
            }
            VillageToggleKey(label: "译", isOn: game.showsEnglish, hint: "Translation") {
                game.showsEnglish.toggle()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(VillageStyle.lacquer)
    }

    private func sheetView(_ sheet: VillagePaper.Sheet, tilt: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                VillageChineseText(
                    text: sheet.heading, size: 20, showsPinyin: game.showsPinyin,
                    color: VillageStyle.vermilion, onTapWord: { lookedUp = $0 }
                )
                if game.showsEnglish {
                    Text(sheet.headingEnglish)
                        .font(VillageStyle.latin(12))
                        .foregroundStyle(VillageStyle.fadedText)
                }
            }

            Rectangle()
                .fill(VillageStyle.ink.opacity(0.25))
                .frame(height: 1)

            ForEach(sheet.rows) { row in
                VStack(alignment: .leading, spacing: 1) {
                    VillageChineseText(text: row.zh, size: 17, showsPinyin: game.showsPinyin, onTapWord: { lookedUp = $0 })
                    if game.showsEnglish {
                        Text(row.en)
                            .font(VillageStyle.latin(12, weight: .regular))
                            .foregroundStyle(VillageStyle.fadedText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(VillageStyle.parchment)
        .overlay {
            Rectangle().strokeBorder(VillageStyle.ink.opacity(0.55), lineWidth: 1)
        }
        .overlay(alignment: .top) {
            Circle()
                .fill(VillageStyle.vermilion)
                .overlay { Circle().strokeBorder(VillageStyle.ink, lineWidth: 1) }
                .frame(width: 10, height: 10)
                .offset(y: -4)
                .opacity(tilt == 0 ? 0 : 1)
        }
        .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
        .rotationEffect(.degrees(tilt))
    }

    private var signatureBlock: some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("房客签字")
                    .font(VillageStyle.hanzi(13, weight: .bold))
                    .foregroundStyle(VillageStyle.fadedText)
                ZStack(alignment: .bottomLeading) {
                    Rectangle()
                        .fill(VillageStyle.ink.opacity(0.5))
                        .frame(height: 1)
                    if isSigned {
                        Text("我")
                            .font(.system(size: 30, weight: .regular, design: .serif))
                            .italic()
                            .foregroundStyle(VillageStyle.text)
                            .rotationEffect(.degrees(-6))
                            .padding(.leading, 14)
                            .transition(.opacity.combined(with: .move(edge: .leading)))
                    }
                }
                .frame(height: 40)
            }
            .frame(maxWidth: .infinity)

            Text("已签")
                .font(VillageStyle.hanzi(20, weight: .heavy))
                .foregroundStyle(VillageStyle.vermilion)
                .frame(width: 58, height: 58)
                .overlay {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(VillageStyle.vermilion, lineWidth: 3)
                }
                .rotationEffect(.degrees(-9))
                .scaleEffect(isSigned ? 1 : 2.2)
                .opacity(isSigned ? 0.9 : 0)
        }
        .padding(16)
        .background(VillageStyle.parchment)
        .overlay {
            Rectangle().strokeBorder(VillageStyle.ink.opacity(0.55), lineWidth: 1)
        }
    }

    private var footer: some View {
        VStack(spacing: 8) {
            if let lookedUp {
                VillageWordChip(word: lookedUp, style: .lookup) {
                    game.speak(lookedUp.hanzi)
                }
                .transition(.opacity)
            }

            if isSigning, !isSigned {
                Button {
                    VillageStyle.feedback(.success)
                    game.speak("签字")
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.6)) {
                        isSigned = true
                    }
                } label: {
                    label("签字", "Sign")
                }
                .buttonStyle(VillageButtonStyle())
            } else {
                Button {
                    VillageStyle.tap()
                    game.advance()
                } label: {
                    label(isSigning ? "完成" : "看完了", isSigning ? "Done" : "I've read it")
                }
                .buttonStyle(VillageButtonStyle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(VillageStyle.lacquer)
    }

    private func label(_ zh: String, _ en: String) -> some View {
        HStack(spacing: 8) {
            Text(zh)
                .font(VillageStyle.hanzi(17, weight: .bold))
            Text(en)
                .font(VillageStyle.latin(13))
                .opacity(0.85)
        }
        .frame(maxWidth: .infinity)
    }
}
