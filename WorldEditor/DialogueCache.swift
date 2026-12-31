import AVFoundation
import CryptoKit

actor DialogueCache {
    static let shared = DialogueCache(directory: URL.cachesDirectory.appending(path: "JadeStudio/Dialogue"))
    private let directory: URL
    private let limit: Int
    private var pending: [String: Task<Data, Error>] = [:]
    private var retryAfter: [String: Date] = [:]

    init(directory: URL, limit: Int = 100 * 1024 * 1024) {
        self.directory = directory
        self.limit = limit
    }

    func audio(_ clip: ElevenVoiceAPI.Clip, key: String, api: ElevenVoiceAPI = .live) async throws -> Data {
        let identity = "\(clip.model):zh:\(clip.id):\(clip.speed):\(clip.text)"
        let name = SHA256.hash(data: Data(identity.utf8)).map { String(format: "%02x", $0) }.joined()
        if let job = pending[name] { return try await job.value }
        let file = directory.appending(path: name + ".mp3")
        if let bytes = try? Data(contentsOf: file), playable(bytes) {
            try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
            return bytes
        }
        guard !key.isEmpty, retryAfter[name] ?? .distantPast <= Date() else {
            throw ElevenVoiceAPI.Failure("ElevenLabs audio unavailable. Check the connection and try again shortly.")
        }
        try Task.checkCancellation()
        // A skipped line may already have been billed. Finish and cache it,
        // but let the view cancel its own playback independently.
        let job = Task {
            let data = try await api.speech(clip, key: key)
            guard playable(data) else { throw ElevenVoiceAPI.Failure("Invalid audio response.") }
            store(data, at: file)
            return data
        }
        pending[name] = job
        defer { pending[name] = nil }
        do {
            return try await job.value
        } catch {
            // Plan restrictions are handled per account, not per line. Keep the
            // typed error available after a voice refresh or account switch.
            if (error as? ElevenVoiceAPI.Failure)?.libraryRestricted == true { throw error }
            retryAfter = retryAfter.filter { $0.value > Date() }
            retryAfter[name] = Date().addingTimeInterval(30)
            throw error
        }
    }

    private func playable(_ data: Data) -> Bool {
        guard let audio = try? AVAudioPlayer(data: data, fileTypeHint: AVFileType.mp3.rawValue) else { return false }
        return audio.duration > 0
    }

    private func store(_ data: Data, at file: URL) {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
            let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
            let urls = try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys))
            var total = 0
            var entries: [(URL, Int, Date)] = []
            for url in urls where url.pathExtension == "mp3" {
                let values = try url.resourceValues(forKeys: keys)
                let size = values.fileSize ?? 0
                total += size
                entries.append((url, size, values.contentModificationDate ?? .distantPast))
            }
            guard total > limit else { return }
            for (url, size, _) in entries.sorted(by: { $0.2 < $1.2 }) {
                try fm.removeItem(at: url)
                total -= size
                if total <= limit { break }
            }
        } catch {
            // Storage is optional; play the downloaded bytes even when the disk is full.
        }
    }
}
