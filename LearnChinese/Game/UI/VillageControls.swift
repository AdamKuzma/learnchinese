//
//  VillageControls.swift
//  LearnChinese
//
//  What the player holds: a joystick, the action button, and the quest and word counters at the top.
//

import SwiftUI

/// A joystick that appears wherever the thumb lands.
struct VillageJoystick: View {
    let onChange: (CGVector) -> Void

    @State private var origin: CGPoint?
    @State private var knob = CGSize.zero

    private let reach: CGFloat = 44
    private let baseSize: CGFloat = 116

    var body: some View {
        GeometryReader { proxy in
            let rest = CGPoint(x: min(proxy.size.width / 2, 24 + baseSize / 2), y: proxy.size.height / 2)
            let centre = origin ?? rest

            ZStack {
                Circle()
                    .fill(VillageStyle.ink.opacity(0.55))
                    .overlay { Circle().strokeBorder(VillageStyle.gold.opacity(0.55), lineWidth: 2) }
                    .frame(width: baseSize, height: baseSize)
                    .position(centre)

                Circle()
                    .fill(VillageStyle.parchment)
                    .overlay { Circle().strokeBorder(VillageStyle.ink, lineWidth: 2) }
                    .frame(width: 50, height: 50)
                    .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                    .position(x: centre.x + knob.width, y: centre.y + knob.height)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let start = origin ?? CGPoint(
                            x: min(max(value.startLocation.x, baseSize / 2), max(baseSize / 2, proxy.size.width - baseSize / 2)),
                            y: min(max(value.startLocation.y, baseSize / 2), max(baseSize / 2, proxy.size.height - baseSize / 2))
                        )
                        origin = start
                        var dx = value.location.x - start.x
                        var dy = value.location.y - start.y
                        let length = hypot(dx, dy)
                        if length > reach {
                            dx *= reach / length
                            dy *= reach / length
                        }
                        knob = CGSize(width: dx, height: dy)
                        onChange(CGVector(dx: dx / reach, dy: dy / reach))
                    }
                    .onEnded { _ in
                        origin = nil
                        knob = .zero
                        onChange(.zero)
                    }
            )
        }
        .accessibilityLabel("Joystick")
    }
}

/// The red button: talk to whoever is close, or look at whatever is.
struct VillageActionButton: View {
    @ObservedObject var game: VillageGame

    var body: some View {
        let nearby = game.nearby
        let title = nearby.map { $0.isTalk ? "说话" : "查看" } ?? "…"
        let subtitle = nearby.map { $0.isTalk ? "Talk" : "Look" } ?? ""

        Button {
            VillageStyle.tap()
            game.interact()
        } label: {
            VStack(spacing: 0) {
                Text(title)
                    .font(VillageStyle.hanzi(20, weight: .heavy))
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(VillageStyle.latin(11, weight: .semibold))
                        .opacity(0.85)
                }
            }
            .foregroundStyle(VillageStyle.parchment)
            .frame(width: 88, height: 88)
            .background {
                Circle()
                    .fill(VillageStyle.ink)
                    .offset(y: 4)
                Circle()
                    .fill(nearby == nil ? VillageStyle.wood : VillageStyle.vermilion)
                    .overlay { Circle().strokeBorder(VillageStyle.ink, lineWidth: 2) }
                    .overlay {
                        Circle()
                            .strokeBorder(VillageStyle.gold.opacity(nearby == nil ? 0.25 : 0.8), lineWidth: 1.5)
                            .padding(5)
                    }
            }
        }
        .buttonStyle(VillagePressStyle())
        .disabled(nearby == nil)
        .opacity(nearby == nil ? 0.6 : 1)
        .animation(.easeOut(duration: 0.12), value: nearby)
        .accessibilityLabel(nearby == nil ? "Nothing to do here" : subtitle)
    }
}

private struct VillagePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? 3 : 0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// Joystick on the left, action button on the right. Sits in its own panel in portrait, over the world in landscape.
struct VillageControlsView: View {
    @ObservedObject var game: VillageGame

    var body: some View {
        HStack(spacing: 0) {
            VillageJoystick { game.input = $0 }
            VillageActionButton(game: game)
                .padding(.trailing, 30)
                .padding(.leading, 12)
        }
    }
}

/// The strip at the top of the world: pause, the current quest step, and the word count.
struct VillageHUD: View {
    @ObservedObject var game: VillageGame
    let onPause: () -> Void
    let onQuests: () -> Void
    let onWords: () -> Void

    var body: some View {
        let state = game.state
        HStack(alignment: .top, spacing: 8) {
            Button(action: onPause) {
                Image(systemName: "pause.fill")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(VillageStyle.parchment)
                    .frame(width: 44, height: 44)
                    .background(VillageStyle.lacquer.opacity(0.92), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(VillageStyle.gold.opacity(0.7), lineWidth: 1.5)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pause")

            Button(action: onQuests) {
                questChip(state)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the quest log")

            Button(action: onWords) {
                VStack(spacing: 0) {
                    Text("生词")
                        .font(VillageStyle.hanzi(12, weight: .heavy))
                    Text("\(state.learned.count)/\(VillageVocabulary.all.count)")
                        .font(VillageStyle.latin(11, weight: .bold))
                        .monospacedDigit()
                }
                .foregroundStyle(VillageStyle.parchment)
                .frame(width: 50, height: 44)
                .background(VillageStyle.jade.opacity(0.95), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(VillageStyle.ink, lineWidth: 1.5)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Word journal, \(state.learned.count) of \(VillageVocabulary.all.count) words")
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
    }

    @ViewBuilder
    private func questChip(_ state: VillageState) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if let quest = VillageQuests.quest(state.quest) {
                Text("任务 \(quest.number)/\(VillageQuests.count) · \(quest.zh)")
                    .font(VillageStyle.hanzi(11, weight: .heavy))
                    .foregroundStyle(VillageStyle.vermilion)
                if let objective = quest.objectives.first(where: { !state.has($0.flag) }) {
                    VillageObjectiveRow(objective: objective, state: state, isCompact: true)
                }
            } else {
                Text("全部任务完成")
                    .font(VillageStyle.hanzi(14, weight: .heavy))
                    .foregroundStyle(VillageStyle.vermilion)
                Text("All quests complete. Keep exploring!")
                    .font(VillageStyle.latin(11, weight: .regular))
                    .foregroundStyle(VillageStyle.fadedText)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(VillageStyle.parchment.opacity(0.96), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(VillageStyle.ink, lineWidth: 1.5)
        }
    }
}

/// A banner that names the place the player has walked into, or the room and its word.
struct VillagePlaceBanner: View {
    let title: String
    let pinyin: String
    let english: String
    var isNewWord = false

    var body: some View {
        HStack(spacing: 8) {
            if isNewWord {
                Text("新词")
                    .font(VillageStyle.hanzi(10, weight: .bold))
                    .foregroundStyle(VillageStyle.parchment)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(VillageStyle.vermilion, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            Text(title)
                .font(VillageStyle.hanzi(16, weight: .heavy))
                .foregroundStyle(VillageStyle.parchment)
            if !pinyin.isEmpty {
                Text(pinyin)
                    .font(VillageStyle.latin(13, weight: .semibold))
                    .foregroundStyle(VillageStyle.gold)
            }
            Text(english)
                .font(VillageStyle.latin(13))
                .foregroundStyle(VillageStyle.parchment.opacity(0.8))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(VillageStyle.ink.opacity(0.82), in: Capsule())
        .overlay { Capsule().strokeBorder(VillageStyle.gold.opacity(0.6), lineWidth: 1) }
    }
}
