//
//  VillageVoice.swift
//  LearnChinese
//
//  Reads the game's Chinese out loud. Every character has their own recorded voice; anything without a
//  recording falls back to the system voice, with a pitch and pace per character.
//

import AVFoundation

final class VillageVoice {
    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var hasPreparedSession = false

    func speak(_ text: String, as speaker: VillageSpeaker = .narrator) {
        let spoken = Self.spokenText(text)
        guard spoken.contains(where: \.isCJK) else { return }
        prepareSession()
        stop()

        if let url = VillageVoiceClips.url(for: text, as: speaker), let clip = try? AVAudioPlayer(contentsOf: url) {
            player = clip
            clip.play()
            return
        }

        let utterance = AVSpeechUtterance(string: spoken)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        let (pitch, rate) = Self.delivery(for: speaker)
        utterance.pitchMultiplier = pitch
        utterance.rate = rate
        synthesizer.speak(utterance)
    }

    func stop() {
        player?.stop()
        player = nil
        synthesizer.stopSpeaking(at: .immediate)
    }

    /// Stage directions such as （打电话） are for reading, not for saying.
    nonisolated static func spokenText(_ text: String) -> String {
        var result = ""
        var depth = 0
        for character in text {
            switch character {
            case "（", "(": depth += 1
            case "）", ")": depth = max(0, depth - 1)
            default: if depth == 0 { result.append(character) }
            }
        }
        return result
    }

    private static func delivery(for speaker: VillageSpeaker) -> (pitch: Float, rate: Float) {
        switch speaker {
        case .narrator: (1.0, 0.44)
        case .player: (1.05, 0.45)
        case .li: (1.12, 0.50)
        case .wang: (0.82, 0.43)
        case .lin: (1.18, 0.45)
        case .zhang: (1.3, 0.40)
        case .chen: (0.76, 0.42)
        case .liu: (0.9, 0.46)
        case .grandpa: (0.66, 0.36)
        case .kid: (1.55, 0.48)
        }
    }

    private func prepareSession() {
        guard !hasPreparedSession else { return }
        hasPreparedSession = true
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers])
        try? session.setActive(true)
    }
}

/// The recorded lines in the bundle. `vg_voice_manifest.json` maps "<speaker>|<spoken text>" to a clip name;
/// Tools/VillageVoice builds both from the story.
nonisolated enum VillageVoiceClips {
    static let manifest: [String: String] = {
        guard let url = Bundle.main.url(forResource: "vg_voice_manifest", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder().decode([String: String].self, from: data)
        else { return [:] }
        return entries
    }()

    /// What a line is filed under, or nil when there is nothing in it to say.
    static func key(_ text: String, as speaker: VillageSpeaker) -> String? {
        let spoken = VillageVoice.spokenText(text).trimmingCharacters(in: .whitespacesAndNewlines)
        guard spoken.contains(where: \.isCJK) else { return nil }
        return "\(speaker.rawValue)|\(spoken)"
    }

    static func url(for text: String, as speaker: VillageSpeaker) -> URL? {
        guard let key = key(text, as: speaker), let name = manifest[key] else { return nil }
        return Bundle.main.url(forResource: name, withExtension: "m4a")
    }
}
