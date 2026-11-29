//
//  ChineseVoiceCapture.swift
//  LearnChinese
//

import AVFoundation
import Combine
import Foundation
import Speech

@MainActor
final class ChineseVoiceCapture: ObservableObject {
    enum Authorization: Equatable {
        case unknown
        case granted
        case microphoneDenied
        case speechDenied
    }

    @Published private(set) var authorization: Authorization = .unknown
    @Published private(set) var isRecording = false
    @Published private(set) var isTranscribing = false

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private let session = AVAudioSession.sharedInstance()
    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var recordingStartedAt: Date?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var sessionID = UUID()

    func prepare() async {
        let microphoneGranted = await AVAudioApplication.requestRecordPermission()
        let speechGranted = await Self.requestSpeechAuthorization()
        if !microphoneGranted {
            authorization = .microphoneDenied
        } else if !speechGranted {
            authorization = .speechDenied
        } else {
            authorization = .granted
        }
    }

    func beginHolding() throws {
        guard !isRecording, !isTranscribing else { return }
        guard authorization == .granted else {
            throw authorization == .speechDenied
                ? ChineseVoiceCaptureError.speechDenied
                : ChineseVoiceCaptureError.microphoneDenied
        }
        guard let recognizer, recognizer.isAvailable else {
            throw ChineseVoiceCaptureError.recognizerUnavailable
        }

        sessionID = UUID()
        try activateSession()

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("daily-voice-\(UUID().uuidString).caf")
        let recorder: AVAudioRecorder
        do {
            recorder = try AVAudioRecorder(url: url, settings: Self.recordingSettings)
        } catch {
            deactivateSession()
            throw error
        }
        recorder.prepareToRecord()
        guard recorder.record() else {
            deactivateSession()
            throw ChineseVoiceCaptureError.failed
        }

        self.recorder = recorder
        recordingURL = url
        recordingStartedAt = Date()
        isRecording = true
    }

    func endHolding() async throws -> String? {
        guard isRecording else { return nil }
        let id = sessionID
        let startedAt = recordingStartedAt ?? .distantPast
        let url = recordingURL

        stopRecorder()
        guard id == sessionID, let url else { return nil }

        let duration = Date().timeIntervalSince(startedAt)
        guard duration >= 0.4 else {
            try? FileManager.default.removeItem(at: url)
            throw ChineseVoiceCaptureError.tooShort
        }

        isTranscribing = true
        defer { isTranscribing = false }
        defer { try? FileManager.default.removeItem(at: url) }

        let text = try await transcribe(url: url)
        guard id == sessionID else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !SpokenChinese.forEvaluation(trimmed).isEmpty else {
            throw ChineseVoiceCaptureError.emptyTranscript
        }
        return trimmed
    }

    func cancel() {
        sessionID = UUID()
        stopRecorder()
        recognitionTask?.cancel()
        recognitionTask = nil
        isTranscribing = false
        if let recordingURL {
            try? FileManager.default.removeItem(at: recordingURL)
            self.recordingURL = nil
        }
    }

    private func stopRecorder() {
        recorder?.stop()
        recorder = nil
        isRecording = false
        recordingStartedAt = nil
        deactivateSession()
    }

    private func activateSession() throws {
        // .spokenAudio is only valid for playback, so pairing it with .record
        // fails with OSStatus -50. Measurement keeps the recording raw for speech.
        try session.setCategory(
            .playAndRecord,
            mode: .measurement,
            options: [.defaultToSpeaker, .allowBluetoothHFP]
        )
        try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)
        try session.setActive(true)
    }

    private func deactivateSession() {
        try? session.setActive(false, options: [.notifyOthersOnDeactivation])
    }

    private func transcribe(url: URL) async throws -> String {
        guard let recognizer, recognizer.isAvailable else {
            throw ChineseVoiceCaptureError.recognizerUnavailable
        }

        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = true
        request.taskHint = .dictation

        let gate = ResumeGate()
        return try await withCheckedThrowingContinuation { continuation in
            let task = recognizer.recognitionTask(with: request) { result, error in
                gate.handle(
                    text: result?.bestTranscription.formattedString,
                    isFinal: result?.isFinal ?? false,
                    error: error,
                    continuation: continuation
                )
            }
            recognitionTask = task

            Task { @MainActor in
                try? await Task.sleep(for: .seconds(20))
                gate.finishTimeout(continuation: continuation)
                task.cancel()
            }
        }
    }

    private static let recordingSettings: [String: Any] = [
        AVFormatIDKey: Int(kAudioFormatLinearPCM),
        AVSampleRateKey: 16_000.0,
        AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsFloatKey: false
    ]

    private static func requestSpeechAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }
}

enum ChineseVoiceCaptureError: LocalizedError {
    case microphoneDenied
    case speechDenied
    case recognizerUnavailable
    case tooShort
    case emptyTranscript
    case timedOut
    case failed

    var errorDescription: String? {
        switch self {
        case .microphoneDenied:
            return "Allow microphone access to record your answer."
        case .speechDenied:
            return "Allow speech recognition to turn your answer into Chinese."
        case .recognizerUnavailable:
            return "Chinese speech recognition isn't available right now."
        case .tooShort:
            return "Hold the mic a little longer, then release."
        case .emptyTranscript:
            return "Couldn't hear any words. Try again a bit closer to the mic."
        case .timedOut:
            return "Transcription took too long. Try again."
        case .failed:
            return "Couldn't transcribe that recording."
        }
    }
}

private final class ResumeGate: @unchecked Sendable {
    private let lock = NSLock()
    private var resumed = false
    private var latest = ""

    func finishTimeout(continuation: CheckedContinuation<String, Error>) {
        let spoken = takeLatestIfNeeded()
        guard let spoken else { return }
        if spoken.isEmpty {
            continuation.resume(throwing: ChineseVoiceCaptureError.timedOut)
        } else {
            continuation.resume(returning: spoken)
        }
    }

    func handle(
        text: String?,
        isFinal: Bool,
        error: Error?,
        continuation: CheckedContinuation<String, Error>
    ) {
        lock.lock()
        if let text {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                latest = trimmed
            }
        }
        let shouldResume = isFinal || error != nil
        let spoken = shouldResume && !resumed ? latest : nil
        if spoken != nil {
            resumed = true
        }
        lock.unlock()

        guard let spoken else { return }
        if spoken.isEmpty {
            continuation.resume(throwing: ChineseVoiceCaptureError.emptyTranscript)
        } else {
            continuation.resume(returning: spoken)
        }
    }

    private func takeLatestIfNeeded() -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard !resumed else { return nil }
        resumed = true
        return latest
    }
}
