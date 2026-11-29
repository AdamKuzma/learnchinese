//
//  DailyVoiceView.swift
//  LearnChinese
//

import Combine
import SwiftData
import SwiftUI
import UIKit

struct DailyVoiceView: View {
    private enum Phase {
        case generating
        case speaking
        case evaluating
        case failed
    }

    @State private var phase: Phase = .generating
    @State private var prompt: DailyVoicePrompt?
    @State private var transcript = ""
    @State private var evaluation: DailyVoiceEvaluation?
    @State private var errorMessage: String?
    @State private var isHolding = false
    @State private var savedVocabularyHanzi: Set<String> = []
    @State private var savedGrammarHanzi: Set<String> = []
    @StateObject private var capture = ChineseVoiceCapture()
    @ObservedObject private var speaker = ChineseSentenceSpeaker.shared

    @Environment(\.modelContext) private var modelContext
    @Query private var cards: [Flashcard]
    private let service = OpenAIFlashcardDetailsService.shared

    var body: some View {
        Group {
            if phase == .generating {
                VStack(spacing: 20) {
                    AgentPixelLoader(pattern: .orbit, accessibilityLabel: "Writing a prompt")
                    Text("Writing a prompt")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.appBackground.ignoresSafeArea())
            } else {
                speakingScreen
            }
        }
        .navigationTitle("Daily Voice")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if phase != .generating {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await loadPrompt() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(phase == .evaluating || capture.isRecording || capture.isTranscribing)
                    .accessibilityLabel("New prompt")
                }
            }
        }
        .task {
            async let permissions: Void = capture.prepare()
            await loadPrompt()
            await permissions
        }
        .onDisappear {
            speaker.stop()
            capture.cancel()
        }
    }

    private var speakingScreen: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        switch phase {
                        case .generating:
                            EmptyView()
                        case .failed:
                            VStack(alignment: .leading, spacing: 12) {
                                Text(errorMessage ?? "Couldn't create a prompt.")
                                    .foregroundStyle(.red)
                                Button("Try again") {
                                    Task { await loadPrompt() }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .appRaisedCard()
                        case .speaking, .evaluating:
                            if let prompt {
                                promptSection(prompt)
                            }
                            if !transcript.isEmpty {
                                AppLabeledBlock(title: "Your answer") {
                                    Text(transcript)
                                        .font(.title3.weight(.semibold))
                                        .textSelection(.enabled)
                                }
                            }
                            if let evaluation {
                                AppLabeledBlock(title: evaluation.verdict.title) {
                                    Text(evaluation.feedback)
                                }
                                .id("daily-voice-result")
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
                }
                .scrollContentBackground(.hidden)
                .onChange(of: evaluation) { _, newValue in
                    guard newValue != nil else { return }
                    withAnimation {
                        proxy.scrollTo("daily-voice-result", anchor: .bottom)
                    }
                }
            }

            if phase == .speaking || phase == .evaluating {
                responseControls
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }
        }
        .background(Color.appBackground.ignoresSafeArea())
    }

    private func promptSection(_ prompt: DailyVoicePrompt) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            TappableChineseSentence(
                words: ChineseWordSegmenter.segment(prompt.chinese),
                font: .title2.weight(.semibold),
                savedHanzi: savedHanzi(for: .vocabulary).union(savedHanzi(for: .grammar)),
                onToggle: toggleWordInFlashcards
            )
            Button {
                speaker.toggle(prompt.chinese)
            } label: {
                Image(systemName: speaker.isSpeaking(prompt.chinese) ? "speaker.wave.2.fill" : "speaker.wave.2")
                    .font(.title3)
                    .frame(width: 44, height: 32, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .disabled(capture.isRecording || capture.isTranscribing)
            .accessibilityLabel(speaker.isSpeaking(prompt.chinese) ? "Stop sentence" : "Play sentence")
            Text(prompt.english)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var responseControls: some View {
        VStack(spacing: 16) {
            switch capture.authorization {
            case .unknown:
                ProgressView()
                Text("Preparing microphone…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            case .microphoneDenied, .speechDenied:
                Text(permissionMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            case .granted:
                micButton
                statusLine
                if let errorMessage, phase == .speaking {
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }
                if canSubmit {
                    Button("Submit") {
                        Task { await submit() }
                    }
                    .frame(maxWidth: .infinity)
                    .appRaisedCard()
                }
            }
        }
    }

    private var micButton: some View {
        ZStack {
            Circle()
                .fill(capture.isRecording ? Color.activityAccent : Color.appSecondaryBackground)
                .overlay {
                    Circle()
                        .stroke(Color.appSecondaryBorder, lineWidth: capture.isRecording ? 0 : 0.5)
                }
            Image(systemName: "mic.fill")
                .font(.system(size: 52))
                .foregroundStyle(capture.isRecording ? Color.white : Color.appForeground)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            HoldMicControlRepresentable(
                isEnabled: canRecord,
                onPress: pressBegan,
                onRelease: pressEnded
            )
        }
        .frame(width: 148, height: 148)
        .accessibilityElement(children: .contain)
        .scaleEffect(capture.isRecording ? 1.05 : 1)
        .animation(.easeOut(duration: 0.12), value: capture.isRecording)
        .opacity(canRecord || capture.isRecording ? 1 : 0.45)
    }

    private var statusLine: some View {
        HStack(spacing: 8) {
            if capture.isTranscribing || phase == .evaluating {
                ProgressView()
            }
            Text(statusText)
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }

    private var permissionMessage: String {
        switch capture.authorization {
        case .speechDenied:
            return "Allow speech recognition to turn your voice into Chinese."
        default:
            return "Allow microphone access to record your answer."
        }
    }

    private var statusText: String {
        if phase == .evaluating {
            return "Checking your answer…"
        }
        if capture.isTranscribing {
            return "Transcribing…"
        }
        if capture.isRecording {
            return "Recording…"
        }
        if transcript.isEmpty {
            return "Hold to speak"
        }
        return "Hold to speak again"
    }

    private var canRecord: Bool {
        phase == .speaking
            && capture.authorization == .granted
            && !capture.isTranscribing
    }

    private var canSubmit: Bool {
        phase == .speaking
            && evaluation == nil
            && !capture.isRecording
            && !capture.isTranscribing
            && !SpokenChinese.forEvaluation(transcript).isEmpty
    }

    private func pressBegan() {
        guard !isHolding, canRecord else { return }
        speaker.stop()
        do {
            try capture.beginHolding()
            isHolding = true
            evaluation = nil
            errorMessage = nil
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        } catch {
            isHolding = false
            errorMessage = error.localizedDescription
        }
    }

    private func pressEnded() {
        guard isHolding else { return }
        isHolding = false
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        Task {
            do {
                if let text = try await capture.endHolding() {
                    transcript = text
                    evaluation = nil
                    errorMessage = nil
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func loadPrompt() async {
        speaker.stop()
        capture.cancel()
        isHolding = false
        phase = .generating
        errorMessage = nil
        transcript = ""
        evaluation = nil
        do {
            prompt = try await service.generateDailyVoicePrompt(level: SharedStore.hskLevel)
            phase = .speaking
        } catch {
            errorMessage = error.localizedDescription
            phase = .failed
        }
    }

    private func submit() async {
        guard let prompt, canSubmit else { return }
        let answer = transcript
        phase = .evaluating
        errorMessage = nil
        do {
            evaluation = try await service.evaluateDailyVoice(prompt: prompt, transcript: answer)
            phase = .speaking
        } catch {
            phase = .speaking
            errorMessage = error.localizedDescription
        }
    }

    private func normalizedHanzi(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func savedHanzi(for kind: FlashcardKind) -> Set<String> {
        let fromStore = Set(
            cards
                .filter { $0.cardKind == kind }
                .map { normalizedHanzi($0.hanzi) }
        )
        let fromSession = kind == .grammar ? savedGrammarHanzi : savedVocabularyHanzi
        return fromStore.union(fromSession)
    }

    private func isSaved(_ hanzi: String, kind: FlashcardKind) -> Bool {
        savedHanzi(for: kind).contains(normalizedHanzi(hanzi))
    }

    private func existingFlashcard(for hanzi: String, kind: FlashcardKind) -> Flashcard? {
        let target = normalizedHanzi(hanzi)
        return cards.first { normalizedHanzi($0.hanzi) == target && $0.cardKind == kind }
    }

    private func toggleWordInFlashcards(_ word: MissionWord) {
        let hanzi = normalizedHanzi(word.hanzi)
        if let existing = cards.first(where: { normalizedHanzi($0.hanzi) == hanzi }) {
            removeFlashcard(hanzi: hanzi, kind: existing.cardKind)
            return
        }
        let kind = HSKCatalog.bundled.preferredSavedKind(for: hanzi)
        let pending = PendingVoiceWord(
            hanzi: hanzi,
            pinyin: word.pinyin.trimmingCharacters(in: .whitespacesAndNewlines),
            english: word.english.trimmingCharacters(in: .whitespacesAndNewlines),
            kind: kind
        )
        guard !isSaved(pending.hanzi, kind: kind) else {
            removeFlashcard(hanzi: pending.hanzi, kind: kind)
            return
        }
        AppHaptics.addedItem()
        Task { await saveFlashcard(pending) }
    }

    private func removeFlashcard(hanzi: String, kind: FlashcardKind) {
        let target = normalizedHanzi(hanzi)
        if let existing = existingFlashcard(for: target, kind: kind) {
            modelContext.delete(existing)
            try? modelContext.save()
        }
        if kind == .grammar {
            savedGrammarHanzi.remove(target)
        } else {
            savedVocabularyHanzi.remove(target)
        }
    }

    private func markSaved(_ hanzi: String, kind: FlashcardKind) {
        if kind == .grammar {
            savedGrammarHanzi.insert(hanzi)
        } else {
            savedVocabularyHanzi.insert(hanzi)
        }
    }

    @MainActor
    private func saveFlashcard(_ pending: PendingVoiceWord) async {
        let hanzi = pending.hanzi
        guard existingFlashcard(for: hanzi, kind: pending.kind) == nil else {
            markSaved(hanzi, kind: pending.kind)
            return
        }

        let card = Flashcard(
            hanzi: hanzi,
            pinyin: pending.pinyin,
            english: pending.english,
            kind: pending.kind
        )
        modelContext.insert(card)
        try? modelContext.save()
        markSaved(hanzi, kind: pending.kind)
        FlashcardDetailsPrefetcher.shared.prefetch(card, in: modelContext)
    }
}

private struct PendingVoiceWord {
    let hanzi: String
    let pinyin: String
    let english: String
    let kind: FlashcardKind
}

private struct HoldMicControlRepresentable: UIViewRepresentable {
    var isEnabled: Bool
    var onPress: () -> Void
    var onRelease: () -> Void

    func makeUIView(context: Context) -> HoldMicControl {
        HoldMicControl()
    }

    func updateUIView(_ uiView: HoldMicControl, context: Context) {
        uiView.isEnabled = isEnabled
        uiView.onPress = onPress
        uiView.onRelease = onRelease
    }
}

private final class HoldMicControl: UIControl {
    var onPress: () -> Void = {}
    var onRelease: () -> Void = {}
    private var pressed = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isExclusiveTouch = true
        isAccessibilityElement = true
        accessibilityLabel = "Hold to record"
        accessibilityHint = "Press and hold, then release to transcribe your Chinese."
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        guard isEnabled, !pressed else { return false }
        pressed = true
        onPress()
        return true
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        endPress()
    }

    override func cancelTracking(with event: UIEvent?) {
        endPress()
    }

    private func endPress() {
        guard pressed else { return }
        pressed = false
        onRelease()
    }
}
