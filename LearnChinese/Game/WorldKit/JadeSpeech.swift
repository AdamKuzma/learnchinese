import AVFoundation
import SwiftUI

extension JadeCharacter {
    // Existing projects predate voice assignments. Keep their saved overrides.
    var automaticVoice: String {
        switch questName {
        case "王梅": return "rBhzOvBlLbfbID0p19ok" // Helen
        case "陈伯": return "007rapvffUWW4JvRagws" // Bo
        case "林小雨": return "BqljjWyTnrioXPCNkCd4" // Stella Gu
        case "周建国": return "wANHrjUjSeu6xPACDSus" // alvinluo
        case "李明": return "cwzmKSYMCC9Aym1ymCnt" // Mr. Chen
        default:
            let pool = appearance.face == .male
                ? ["XAV9ErNepIMDFPmlJ3pQ", "lkK6X9yp6sIA3vecwS2p", "LjBeyznFen1k3zaKo7qS"]
                : ["sWFjfLoPg7p07sMt2Cfl", "BqljjWyTnrioXPCNkCd4", "rBhzOvBlLbfbID0p19ok"]
            return pool[Int(id.uuid.0) % pool.count]
        }
    }
}

struct JadeSpeechLine: Equatable {
    let voice: String
    let text: String
    let speed: Double
    let speaker: UUID
    let male: Bool

    init?(_ npc: JadeCharacter, _ line: JadeLine) {
        text = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, npc.voiceID != "silent" else { return nil }
        voice = npc.voiceID.isEmpty ? npc.automaticVoice : npc.voiceID
        speed = npc.speed
        speaker = npc.id
        male = npc.appearance.face == .male
    }
}

// Only Studio supplies a network provider; no credentials in published worlds.
typealias JadeSpeechProvider = @MainActor (JadeSpeechLine) async throws -> Data

private struct JadeSpeechKey: EnvironmentKey {
    nonisolated static let defaultValue: JadeSpeechProvider? = nil
}

extension EnvironmentValues {
    var jadeSpeechProvider: JadeSpeechProvider? {
        get { self[JadeSpeechKey.self] }
        set { self[JadeSpeechKey.self] = newValue }
    }
}

@MainActor @Observable final class JadeSpeech {
    static let muteKey = "jade.dialogue.muted"
    private var player: AVAudioPlayer?
    private var local: AVSpeechSynthesizer?
    private var task: Task<Void, Never>?
    private(set) var loading = false
    private(set) var failed = false

    func stop() {
        task?.cancel()
        task = nil
        player?.stop()
        player = nil
        local?.stopSpeaking(at: .immediate)
        loading = false
        failed = false
    }

    func play(_ line: JadeSpeechLine?, provider: JadeSpeechProvider?) {
        stop()
        guard let line else { return }
        loading = true
        task = Task { [weak self] in
            // Skip lines that the player immediately dismisses or skips.
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            if let provider {
                let data = try? await provider(line)
                guard !Task.isCancelled, let self else { return }
                loading = false
                guard let data, let audio = try? AVAudioPlayer(data: data, fileTypeHint: AVFileType.mp3.rawValue),
                      audio.play() else {
                    failed = true
                    return
                }
                player = audio
                return
            }
            // Only standalone worlds without a Studio provider use device speech.
            guard let self else { return }
            loading = false
            let utterance = AVSpeechUtterance(string: line.text)
            let voices = AVSpeechSynthesisVoice.speechVoices().filter {
                $0.language == "zh-CN" && $0.gender == (line.male ? .male : .female)
            }
            utterance.voice = voices.isEmpty ? AVSpeechSynthesisVoice(language: "zh-CN")
                : voices[Int(line.speaker.uuid.0) % voices.count]
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate * Float(line.speed)
            utterance.pitchMultiplier = line.male ? 0.92 : 1.04
            if local == nil { local = AVSpeechSynthesizer() }
            local?.speak(utterance)
        }
    }
}
