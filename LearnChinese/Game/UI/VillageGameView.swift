//
//  VillageGameView.swift
//  LearnChinese
//
//  The village game, start to finish: the title screen, the world with its controls,
//  and whatever the story is showing on top of it.
//

import SpriteKit
import SwiftUI

struct VillageGameView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var game = VillageGame()

    @State private var isPlaying = false
    @State private var menu: Menu?
    @State private var arrivedAt: VillageMap.Title?

    private enum Menu {
        case pause, quests, words
    }

    var body: some View {
        ZStack {
            VillageStyle.ink.ignoresSafeArea()

            if isPlaying {
                play
                    .transition(.opacity)
            } else {
                VillageTitleView(game: game) { fresh in
                    game.start(fresh: fresh)
                    withAnimation(.easeInOut(duration: 0.35)) {
                        isPlaying = true
                    }
                } onExit: {
                    dismiss()
                }
                .transition(.opacity)
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onChange(of: menu) { _, menu in
            game.isPaused = menu != nil
            if menu != nil {
                game.input = .zero
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                game.leave()
            }
        }
        .onDisappear {
            game.leave()
        }
        #if DEBUG
        .onAppear(perform: applyDebugOptions)
        #endif
    }

    // MARK: - Playing

    private var play: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width > proxy.size.height

            ZStack {
                if isWide {
                    world
                        .ignoresSafeArea()
                    VStack {
                        Spacer()
                        VillageControlsView(game: game)
                            .frame(height: min(190, proxy.size.height * 0.55))
                            .opacity(game.session.isBusy ? 0 : 1)
                    }
                } else {
                    VStack(spacing: 0) {
                        world
                            .ignoresSafeArea(edges: .top)
                        VillageControlsView(game: game)
                            .opacity(game.session.isBusy ? 0 : 1)
                            .frame(height: min(230, max(170, proxy.size.height * 0.26)))
                            .background {
                                VillageStyle.lacquer
                                    .overlay(alignment: .top) {
                                        Rectangle()
                                            .fill(VillageStyle.gold.opacity(0.7))
                                            .frame(height: 2)
                                    }
                                    .ignoresSafeArea(edges: .bottom)
                            }
                    }
                }

                VStack(spacing: 8) {
                    VillageHUD(game: game) {
                        menu = .pause
                    } onQuests: {
                        menu = .quests
                    } onWords: {
                        menu = .words
                    }
                    banners
                    Spacer()
                }

                presentation
                menus
            }
        }
        .onChange(of: game.placeTitle?.zh) { _, _ in
            announceArrival()
        }
        .onAppear(perform: announceArrival)
        .onGeometryChange(for: CGFloat.self) { proxy in
            // The world runs under the status bar in portrait, so the quest strip covers that much more of it.
            proxy.size.width > proxy.size.height ? 62 : proxy.safeAreaInsets.top + 62
        } action: { inset in
            game.scene.topInset = inset
        }
    }

    private var world: some View {
        SpriteView(scene: game.scene, preferredFramesPerSecond: 60)
    }

    private var banners: some View {
        VStack(spacing: 6) {
            if let arrivedAt {
                VillagePlaceBanner(title: arrivedAt.zh, pinyin: "", english: arrivedAt.en)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            if let notice = game.roomNotice {
                VillagePlaceBanner(title: notice.word.hanzi, pinyin: notice.word.pinyin, english: notice.word.english, isNewWord: notice.isNew)
                    .id(notice.id)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.25), value: arrivedAt?.zh)
        .animation(.easeOut(duration: 0.25), value: game.roomNotice)
        .allowsHitTesting(false)
    }

    private func announceArrival() {
        guard let title = game.placeTitle else { return }
        arrivedAt = title
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            if arrivedAt?.zh == title.zh {
                arrivedAt = nil
            }
        }
    }

    /// Whatever the story has put in front of the player.
    @ViewBuilder
    private var presentation: some View {
        let step = game.session.step
        ZStack {
            switch game.session.current {
            case .line(let line):
                VillageDialogueView(game: game, line: line, step: step)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            case .choice(let choice):
                VillageDialogueView(game: game, line: choice.prompt, choice: choice, step: step)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            case .card(let word):
                dimmed { VillageWordCardView(game: game, word: word).id(step) }
            case .document(let document):
                dimmed { VillageDocumentView(game: game, document: document).id(step) }
            case .questComplete(let quest):
                dimmed { VillageQuestCompleteView(game: game, quest: quest).id(step) }
            case .ending:
                dimmed { VillageEndingView(game: game) }
            case nil:
                EmptyView()
            }
        }
        .animation(.easeOut(duration: 0.2), value: presentationKind)
    }

    /// Lines and questions share the dialogue box, so going from one to the next should not animate it away.
    private var presentationKind: Int {
        switch game.session.current {
        case nil: 0
        case .line, .choice: 1
        case .card: 2
        case .document: 3
        case .questComplete: 4
        case .ending: 5
        }
    }

    @ViewBuilder
    private var menus: some View {
        ZStack {
            switch menu {
            case .pause:
                dimmed {
                    VillagePauseView(game: game) {
                        menu = nil
                    } onRestart: {
                        menu = nil
                        game.start(fresh: true)
                    } onExit: {
                        dismiss()
                    }
                }
            case .quests:
                dimmed { VillageQuestLogView(game: game) { menu = nil } }
            case .words:
                dimmed { VillageWordJournalView(game: game) { menu = nil } }
            case nil:
                EmptyView()
            }
        }
        .animation(.easeOut(duration: 0.2), value: menu)
    }

    private func dimmed<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
            content()
        }
        .transition(.opacity)
    }

    // MARK: - Debugging

    #if DEBUG
    /// Debug builds read the VILLAGE_DEBUG environment variable when the game opens, to jump straight to a moment
    /// worth looking at. For example `quest=6,apartment=b,play=1` starts at quest 6 having leaned towards
    /// apartment B and skips the title screen. Other options: `map=shop,x=269,y=330`, `do=talk:chen.shop`,
    /// `taps=3`, `walk=right:2;up:1`, `menu=words`, `landscape=1`, `ending=1`, `fresh=1`.
    private func applyDebugOptions() {
        guard let raw = ProcessInfo.processInfo.environment["VILLAGE_DEBUG"], !isPlaying else { return }
        var options: [String: String] = [:]
        for pair in raw.split(separator: ",") {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                options[parts[0]] = parts[1]
            }
        }
        if let quest = options["quest"].flatMap(Int.init) {
            game.debugSkip(toQuest: quest, renting: options["apartment"] == "b" ? .b : .a)
        }
        if options["ending"] == "1" {
            game.debugReplayEnding()
        }
        if let map = options["map"], let x = options["x"].flatMap(Double.init), let y = options["y"].flatMap(Double.init) {
            game.debugPlace(map: map, x: x, y: y)
        }
        if options["play"] == "1" {
            game.start(fresh: options["fresh"] == "1")
            isPlaying = true
        }
        switch options["menu"] {
        case "quests": menu = .quests
        case "words": menu = .words
        case "pause": menu = .pause
        default: break
        }
        if options["landscape"] == "1" {
            Task {
                try? await Task.sleep(for: .seconds(0.6))
                let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                scenes.first?.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { print("VILLAGE rotate failed: \($0)") }
            }
        }
        if let walk = options["walk"] {
            // `walk=right:2;up:1.5` pushes the joystick that way for that many seconds, one leg after another.
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                for leg in walk.split(separator: ";") {
                    let parts = leg.split(separator: ":").map(String.init)
                    guard parts.count == 2, let seconds = Double(parts[1]) else { continue }
                    while game.session.isBusy { game.advance() }
                    switch parts[0] {
                    case "left": game.input = CGVector(dx: -1, dy: 0)
                    case "right": game.input = CGVector(dx: 1, dy: 0)
                    case "up": game.input = CGVector(dx: 0, dy: -1)
                    case "down": game.input = CGVector(dx: 0, dy: 1)
                    default: game.input = .zero
                    }
                    try? await Task.sleep(for: .seconds(seconds))
                }
                game.input = .zero
            }
        }
        if let action = options["do"] {
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                game.debugPerform(action, taps: options["taps"].flatMap(Int.init) ?? 0)
            }
        }
    }
    #endif
}

// MARK: - Title screen

struct VillageTitleView: View {
    @ObservedObject var game: VillageGame
    let onPlay: (_ fresh: Bool) -> Void
    let onExit: () -> Void

    @State private var isConfirmingNewGame = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        let state = game.state
        let isShort = verticalSizeClass == .compact

        ZStack {
            VillagePixelImage(name: "vg_scene_village")
                .aspectRatio(640.0 / 360.0, contentMode: .fill)
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .clipped()
                .ignoresSafeArea()
            LinearGradient(
                colors: [VillageStyle.ink.opacity(0.35), VillageStyle.ink.opacity(0.15), VillageStyle.ink.opacity(0.92)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Button(action: onExit) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundStyle(VillageStyle.parchment)
                            .frame(width: 44, height: 44)
                            .background(VillageStyle.lacquer.opacity(0.92), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(VillageStyle.gold.opacity(0.7), lineWidth: 1.5)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back to the app")
                    Spacer()
                    VillageWorldMenu()
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)

                Spacer(minLength: 12)

                VStack(spacing: 8) {
                    Text("租房记")
                        .font(VillageStyle.hanzi(isShort ? 36 : 54, weight: .heavy))
                        .foregroundStyle(VillageStyle.parchment)
                        .shadow(color: VillageStyle.ink, radius: 0, x: 0, y: 4)
                    Text("zū fáng jì")
                        .font(VillageStyle.latin(15, weight: .semibold))
                        .foregroundStyle(VillageStyle.gold)
                    Text("A Home on Qingwa Road")
                        .font(VillageStyle.latin(19, weight: .bold))
                        .foregroundStyle(VillageStyle.parchment)
                    Text(isShort
                        ? "Ten quests · \(VillageVocabulary.all.count) words"
                        : "Find an apartment, sign the contract and move in.\nTen quests · \(VillageVocabulary.all.count) words")
                        .font(VillageStyle.latin(13, weight: .regular))
                        .foregroundStyle(VillageStyle.parchment.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, isShort ? 10 : 20)
                .background(VillageStyle.ink.opacity(0.62), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(VillageStyle.gold.opacity(0.55), lineWidth: 1.5)
                }
                .padding(.horizontal, 20)

                Spacer(minLength: 12)

                VStack(spacing: 10) {
                    if game.hasSave {
                        Button {
                            onPlay(false)
                        } label: {
                            buttonLabel("继续", state.quest > VillageQuests.count
                                ? "Continue · all quests complete"
                                : "Continue · quest \(state.quest) of \(VillageQuests.count) · \(state.learned.count) \(state.learned.count == 1 ? "word" : "words")")
                        }
                        .buttonStyle(VillageButtonStyle())

                        if isConfirmingNewGame {
                            VStack(spacing: 8) {
                                Text("Start over? Your quests and collected words will be cleared.")
                                    .font(VillageStyle.latin(13, weight: .regular))
                                    .foregroundStyle(VillageStyle.parchment)
                                    .multilineTextAlignment(.center)
                                HStack(spacing: 10) {
                                    Button {
                                        isConfirmingNewGame = false
                                    } label: {
                                        buttonLabel("不", "Cancel")
                                    }
                                    .buttonStyle(VillageButtonStyle(kind: .secondary))
                                    Button {
                                        onPlay(true)
                                    } label: {
                                        buttonLabel("新游戏", "Start over")
                                    }
                                    .buttonStyle(VillageButtonStyle())
                                }
                            }
                        } else {
                            Button {
                                isConfirmingNewGame = true
                            } label: {
                                buttonLabel("新游戏", "New game")
                            }
                            .buttonStyle(VillageButtonStyle(kind: .secondary))
                        }
                    } else {
                        Button {
                            onPlay(true)
                        } label: {
                            buttonLabel("开始", "Start")
                        }
                        .buttonStyle(VillageButtonStyle())
                    }
                }
                .frame(maxWidth: 360)
                .padding(.horizontal, 24)
                .padding(.bottom, isShort ? 10 : 28)
            }
        }
    }

    private func buttonLabel(_ zh: String, _ en: String) -> some View {
        VStack(spacing: 0) {
            Text(zh)
                .font(VillageStyle.hanzi(18, weight: .heavy))
            Text(en)
                .font(VillageStyle.latin(11))
                .opacity(0.85)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }
}
