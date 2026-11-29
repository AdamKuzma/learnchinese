//
//  ChineseSentenceSpeaker.swift
//  LearnChinese
//

import AVFoundation
import Combine
import SwiftUI

@MainActor
final class ChineseSentenceSpeaker: NSObject, ObservableObject {
    static let shared = ChineseSentenceSpeaker()

    @Published private(set) var spokenText: String?

    private let synthesizer = AVSpeechSynthesizer()
    private let session = AVAudioSession.sharedInstance()
    private var activeUtterance: AVSpeechUtterance?

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    func isSpeaking(_ text: String) -> Bool {
        spokenText == Self.normalized(text)
    }

    func toggle(_ text: String) {
        let trimmed = Self.normalized(text)
        guard !trimmed.isEmpty else { return }
        if spokenText == trimmed {
            stop()
        } else {
            speak(trimmed)
        }
    }

    func stop(matching text: String? = nil) {
        if let text, spokenText != Self.normalized(text) { return }
        let wasSpeaking = spokenText != nil || synthesizer.isSpeaking
        activeUtterance = nil
        spokenText = nil
        synthesizer.stopSpeaking(at: .immediate)
        if wasSpeaking {
            deactivateSession()
        }
    }

    private func speak(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        activeUtterance = utterance
        spokenText = text

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        try? session.setCategory(.playback, mode: .spokenAudio, options: [])
        try? session.setActive(true)
        synthesizer.speak(utterance)
    }

    private func finish(_ utterance: AVSpeechUtterance) {
        guard utterance === activeUtterance else { return }
        activeUtterance = nil
        spokenText = nil
        deactivateSession()
    }

    private func deactivateSession() {
        try? session.setActive(false, options: [.notifyOthersOnDeactivation])
    }

    private static func normalized(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension ChineseSentenceSpeaker: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.finish(utterance)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.finish(utterance)
        }
    }
}

struct ChineseSpeakButton: View {
    let text: String

    @ObservedObject private var speaker = ChineseSentenceSpeaker.shared

    var body: some View {
        Button {
            speaker.toggle(text)
        } label: {
            Image(systemName: speaker.isSpeaking(text) ? "speaker.wave.2.fill" : "speaker.wave.2")
                .font(.body)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .accessibilityLabel(speaker.isSpeaking(text) ? "Stop pronunciation" : "Play pronunciation")
    }
}
