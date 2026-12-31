import AVFoundation
import SwiftUI

struct CharacterVoice: View {
    @Binding var voiceID: String
    @Binding var speed: Double
    let greeting: String
    let automaticVoice: String
    let replacement: VoiceAccount.Replacement?

    @ObservedObject private var account = VoiceAccount.shared
    @StateObject private var audition = VoiceAudition()
    @State private var customSample: String?
    @State private var connectionKey = ""

    private var defaultSample: String {
        let line = greeting.trimmingCharacters(in: .whitespacesAndNewlines)
        return line.isEmpty ? "你好，很高兴认识你！" : String(line.prefix(160))
    }

    private var sample: Binding<String> {
        Binding(get: { customSample ?? defaultSample }, set: { customSample = $0 })
    }

    private var clip: ElevenVoiceAPI.Clip {
        .init(id: voiceID.isEmpty ? automaticVoice : voiceID, speed: speed,
              text: sample.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("ElevenLabs", systemImage: "waveform").font(.headline)
                Spacer()
                if account.loading {
                    ProgressView().controlSize(.small)
                    Text("Loading voices…").font(.caption).foregroundStyle(.secondary)
                } else if !account.key.isEmpty {
                    Button { account.load(refresh: true) } label: {
                        Label("Refresh voices", systemImage: "arrow.clockwise")
                    }.labelStyle(.iconOnly).help("Refresh voices")
                }
            }
            let voices = account.voices ?? []
            Menu {
                Button("Automatic") { voiceID = "" }
                Button("No voice") { voiceID = "silent" }
                Divider()
                ForEach(voices) { voice in
                    Button { voiceID = voice.id } label: {
                        if voiceID == voice.id {
                            Label(voice.title, systemImage: "checkmark")
                        } else {
                            Text(voice.title)
                        }
                    }
                }
            } label: {
                let title = voices.first { $0.id == clip.id }?.title
                Text(voiceID == "silent" ? "No voice" : voiceID.isEmpty
                     ? title.map { "Automatic · \($0)" } ?? "Automatic" : title ?? "Custom voice")
                    .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            }
            if account.libraryRestricted, let replacement, voiceID != "silent",
               let name = voices.first(where: { $0.id == replacement.id })?.name {
                Text("Voice Library restricted by plan. Preview and Play use ElevenLabs · \(name).")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let issue = account.issue {
                Text(issue).foregroundStyle(.orange).font(.caption)
            } else if account.voices?.isEmpty == true {
                Text("No voices found. You can still enter an ID manually.").font(.caption)
            }
            if account.key.isEmpty || account.issue != nil {
                HStack {
                    SecureField("ElevenLabs API key for this session", text: $connectionKey)
                    Button("Connect") {
                        account.connect(connectionKey)
                        connectionKey = ""
                    }.disabled(connectionKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            DisclosureGroup("Advanced") {
                HStack {
                    TextField("Custom voice ID", text: Binding(
                        get: { voiceID },
                        set: { voiceID = $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    ))
                    if account.hasSessionKey {
                        Button("Disconnect") { account.connect("") }
                    }
                }
            }.font(.callout).foregroundStyle(.secondary)
            if voiceID != "silent" && !clip.validID {
                Text("Enter the voice ID only, without spaces or a URL.").foregroundStyle(.orange).font(.caption)
            }
            HStack(spacing: 10) {
                Slider(value: $speed, in: 0.7...1.2, step: 0.01) { Text("Speed") }
                Text("\(speed, specifier: "%.2f")×").monospacedDigit()
                Button { speed = 1 } label: { Label("Reset speed", systemImage: "arrow.counterclockwise") }
                    .labelStyle(.iconOnly).help("Reset speed to 1.00×").disabled(speed == 1)
            }
            Divider()
            HStack {
                Text("Preview text").fontWeight(.medium)
                Spacer()
                if customSample != nil {
                    Button("Use greeting") { customSample = nil }.buttonStyle(.link)
                }
                Text("\(sample.wrappedValue.count)/160").monospacedDigit()
                    .foregroundStyle(sample.wrappedValue.count > 160 ? Color.orange : .secondary)
            }.font(.callout)
            TextField("Enter a short sample", text: sample, axis: .vertical)
                .lineLimit(2...4)
            HStack(spacing: 12) {
                if audition.generating {
                    cancelButton("Generating…")
                } else if audition.playing {
                    Button { audition.stop() } label: { Label("Stop", systemImage: "stop.fill") }
                } else if audition.cached == clip {
                    Button { audition.play() } label: { Label("Replay", systemImage: "play.fill") }
                } else {
                    Button { audition.generate(clip, replacement: replacement) } label: {
                        Label("Generate preview", systemImage: "play.fill")
                    }
                    .disabled(account.key.isEmpty || !clip.validID || clip.text.isEmpty ||
                              sample.wrappedValue.count > 160 || !(0.7...1.2).contains(speed))
                }
                Text("Preview and Play send new lines to ElevenLabs and use credits. Cached lines replay locally. Mute in Play to skip generation.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if let issue = audition.issue {
                Label(issue, systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
        }
        .textFieldStyle(.roundedBorder)
        .onChange(of: clip) { audition.cancel() }
        .onChange(of: account.key) { audition.cancel() }
        .onDisappear { audition.cancel() }
    }

    private func cancelButton(_ status: String) -> some View {
        HStack {
            ProgressView().controlSize(.small)
            Text(status).foregroundStyle(.secondary)
            Button("Cancel") { audition.cancel() }
        }
    }
}

// Only the key and library follow the user between character sheets, in process memory.
@MainActor final class VoiceAccount: ObservableObject {
    static let shared = VoiceAccount(configured: configuredKey()) { key in
        try await ElevenVoiceAPI.live.voices(key: key)
    }
    private static func configuredKey() -> String {
        if let value = ProcessInfo.processInfo.environment["ELEVENLABS_API_KEY"], !value.isEmpty {
            return value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        // Finder launches don't inherit the shell environment. Only the local
        // build may use the CLI's project-level .env, never a map's directory.
        let build = Bundle.main.bundleURL.deletingLastPathComponent()
        let root = build.deletingLastPathComponent()
        guard build.lastPathComponent == "build",
              FileManager.default.fileExists(atPath: root.appending(path: "WorldEditor/build.sh").path),
              let config = try? String(contentsOf: root.appending(path: ".env"), encoding: .utf8) else { return "" }
        for line in config.split(whereSeparator: \.isNewline) {
            let fields = line.split(separator: "=", maxSplits: 1)
            if fields.count == 2 && fields[0].trimmingCharacters(in: .whitespaces) == "ELEVENLABS_API_KEY" {
                return fields[1].trimmingCharacters(in: CharacterSet(charactersIn: " \t\"'"))
            }
        }
        return ""
    }
    private let configured: String
    private let fetch: (String) async throws -> [ElevenVoiceAPI.Voice]
    private var request: Task<Void, Never>?
    @Published private(set) var key: String
    @Published private(set) var voices: [ElevenVoiceAPI.Voice]?
    @Published private(set) var loading = false
    @Published private(set) var issue: String?
    @Published private(set) var libraryRestricted = false
    var hasSessionKey: Bool { key != configured }

    struct Replacement {
        let id: String
        let model: String
    }

    func replacement(for character: JadeCharacter, in cast: [JadeCharacter]) -> Replacement? {
        guard let voices else { return nil }
        let selected = character.voiceID.isEmpty ? automaticVoice(for: character, in: cast) : character.voiceID
        guard voices.first(where: { $0.id == selected })?.category == "professional" else { return nil }
        let preferred = ["王梅": "Sarah", "陈伯": "Bill", "林小雨": "Bella",
                         "周建国": "Roger", "李明": "Eric"]
        let ordered = cast.filter { $0.id != character.id } + [character]
        var available = voices.filter { $0.category == "premade" }
        let reserved = Set(ordered.map(\.voiceID))
        available.removeAll { reserved.contains($0.id) }
        let pool = available
        for npc in ordered.sorted(by: {
            let a = preferred[$0.questName] != nil, b = preferred[$1.questName] != nil
            return a != b ? a : $0.id.uuidString < $1.id.uuidString
        }) where npc.voiceID.isEmpty || voices.contains(where: { $0.id == npc.voiceID && $0.category == "professional" }) {
            let gender = npc.appearance.face == .male ? "male" : "female"
            let pick = preferred[npc.questName].flatMap { name in available.first { $0.name == name || $0.name.hasPrefix(name + " ") } }
                ?? available.first { $0.labels?["gender"] == gender } ?? available.first ?? pool.first
            if npc.id == character.id {
                // Xiaoyu's short, colloquial lines lost syllables on Flash.
                let model = npc.questName == "林小雨" ? "eleven_v3" : ElevenVoiceAPI.model
                return pick.map { Replacement(id: $0.id, model: model) }
            }
            available.removeAll { $0.id == pick?.id }
        }
        return nil
    }

    func dialogue(_ line: JadeSpeechLine, cast: [JadeCharacter]) async throws -> Data {
        await request?.value
        try Task.checkCancellation()
        let npc = cast.first { $0.id == line.speaker }
        let voice = npc.flatMap { $0.voiceID.isEmpty ? automaticVoice(for: $0, in: cast) : nil } ?? line.voice
        return try await audio(.init(id: voice, speed: line.speed, text: line.text),
                               replacement: npc.flatMap { replacement(for: $0, in: cast) })
    }

    func audio(_ clip: ElevenVoiceAPI.Clip, replacement: Replacement?,
               cache: DialogueCache = .shared, api: ElevenVoiceAPI = .live) async throws -> Data {
        guard let replacement else { return try await cache.audio(clip, key: key, api: api) }
        if !libraryRestricted {
            let originalKey = key
            do { return try await cache.audio(clip, key: key, api: api) }
            catch let failure as ElevenVoiceAPI.Failure where failure.libraryRestricted && key == originalKey {
                libraryRestricted = true
            }
        }
        try Task.checkCancellation()
        let alternate = ElevenVoiceAPI.Clip(id: replacement.id, speed: clip.speed, text: clip.text, model: replacement.model)
        return try await cache.audio(alternate, key: key, api: api)
    }

    // Reserve explicit picks and the Anji voices first. Resolve other automatic
    // picks in cast order so opening different conversations cannot swap voices.
    func automaticVoice(for character: JadeCharacter, in cast: [JadeCharacter]) -> String {
        let others = cast.filter { $0.id != character.id }
        let ordered = cast.contains { $0.id == character.id }
            ? cast.map { $0.id == character.id ? character : $0 } : others + [character]
        let names = Set(["王梅", "陈伯", "林小雨", "周建国", "李明"])
        var used = Set(others.filter { !$0.voiceID.isEmpty }.map(\.voiceID))
        let automatic = ordered.filter { $0.id == character.id || $0.voiceID.isEmpty }
        let library = (voices ?? []).filter(\.mandarin)
        for npc in automatic.filter({ names.contains($0.questName) }) + automatic.filter({ !names.contains($0.questName) }) {
            let gender = npc.appearance.face == .male ? "male" : "female"
            let preferred = npc.automaticVoice
            let available = library.filter { !used.contains($0.id) }
            let selected: String
            if !used.contains(preferred) && (voices == nil || voices?.contains(where: { $0.id == preferred }) == true) {
                selected = preferred
            } else {
                selected = available.first { $0.labels?["gender"] == gender }?.id ?? available.first?.id ?? preferred
            }
            if npc.id == character.id { return selected }
            used.insert(selected)
        }
        return character.automaticVoice
    }

    init(configured: String, fetch: @escaping (String) async throws -> [ElevenVoiceAPI.Voice]) {
        self.configured = configured
        self.fetch = fetch
        key = configured
    }

    func connect(_ value: String) {
        request?.cancel()
        loading = false
        issue = nil
        voices = nil
        let manual = value.trimmingCharacters(in: .whitespacesAndNewlines)
        key = manual.isEmpty ? configured : manual
        load()
    }

    func load(refresh: Bool = false) {
        guard !key.isEmpty, !loading, refresh || voices == nil else { return }
        libraryRestricted = false
        loading = true
        issue = nil
        request = Task { [key] in
            do {
                let library = try await fetch(key)
                guard !Task.isCancelled else { return }
                voices = library
            } catch {
                guard !Task.isCancelled else { return }
                issue = (error as? ElevenVoiceAPI.Failure)?.message ?? "Couldn’t load voices. Check your connection and refresh."
            }
            loading = false
            request = nil
        }
    }
}

@MainActor private final class VoiceAudition: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var generating = false
    @Published private(set) var cached: ElevenVoiceAPI.Clip?
    @Published private(set) var playing = false
    @Published private(set) var issue: String?
    private var player: AVAudioPlayer?
    private var task: Task<Void, Never>?

    func generate(_ clip: ElevenVoiceAPI.Clip, replacement: VoiceAccount.Replacement?) {
        cancel()
        generating = true
        task = Task {
            do {
                let data = try await VoiceAccount.shared.audio(clip, replacement: replacement)
                try Task.checkCancellation()
                guard let audio = try? AVAudioPlayer(data: data, fileTypeHint: AVFileType.mp3.rawValue) else {
                    throw ElevenVoiceAPI.Failure("The preview was not playable MP3 audio.")
                }
                player = audio
                audio.delegate = self
                cached = clip
                play()
            } catch {
                guard !Task.isCancelled else { return }
                issue = (error as? ElevenVoiceAPI.Failure)?.message ??
                    (error as? URLError)?.localizedDescription ?? "Unexpected ElevenLabs response. Try again."
            }
            guard !Task.isCancelled else { return }
            generating = false
            task = nil
        }
    }

    func play() {
        guard let player else { return }
        player.currentTime = 0
        playing = player.play()
        issue = playing ? nil : "Unable to play the preview. Check your audio output and replay."
    }

    func stop() {
        player?.stop()
        playing = false
    }

    func cancel() {
        task?.cancel()
        task = nil
        generating = false
        issue = nil
        stop()
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard player === self.player, !player.isPlaying else { return }
            playing = false
            if !flag { issue = "Playback was interrupted. Try replaying the preview." }
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor in
            guard player === self.player else { return }
            stop()
            cached = nil
            issue = "Unable to decode the preview audio."
        }
    }
}

struct ElevenVoiceAPI {
    struct Voice: Decodable, Identifiable {
        let id: String
        let name: String
        let labels: [String: String]?
        var category: String? = nil
        enum CodingKeys: String, CodingKey { case id = "voice_id", name, labels, category }
        var title: String {
            [name, labels?["accent"], labels?["gender"]]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        }
        var mandarin: Bool {
            let language = labels?["language"]?.lowercased() ?? ""
            let description = [language, name, labels?["accent"] ?? ""].joined(separator: " ").lowercased()
            return language == "zh" || language.hasPrefix("zh-") || description.contains("mandarin")
                || description.contains("chinese") || description.contains("普通话")
        }
    }

    struct Clip: Equatable {
        let id: String
        let speed: Double
        let text: String
        var model = ElevenVoiceAPI.model
        var validID: Bool {
            !id.isEmpty && id != "silent" && !id.hasPrefix("sk_") && id.count <= 128 &&
                id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
        }
    }

    struct Failure: Error {
        let message: String
        let libraryRestricted: Bool
        init(_ message: String, libraryRestricted: Bool = false) {
            self.message = message
            self.libraryRestricted = libraryRestricted
        }
    }

    private struct Page: Decodable {
        let voices: [Voice]
        let has_more: Bool
        let next_page_token: String?
    }

    // A redirect must never forward the custom API key header to another host.
    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    static let live: ElevenVoiceAPI = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 60
        return ElevenVoiceAPI(session: URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil))
    }()
    let session: URLSession

    func voices(key: String) async throws -> [Voice] {
        var library: [String: Voice] = [:]
        var seen = Set<String>()
        let size = URLQueryItem(name: "page_size", value: "100")
        var query = [size]
        while true {
            let data = try await send("/v2/voices", key: key, query: query)
            let page = try JSONDecoder().decode(Page.self, from: data)
            for voice in page.voices { library[voice.id] = voice }
            guard page.has_more else { break }
            guard let token = page.next_page_token, !token.isEmpty, seen.insert(token).inserted else {
                throw Failure("Could not load the full voice list. Refresh or enter a voice ID.")
            }
            query = [size, URLQueryItem(name: "next_page_token", value: token)]
        }
        return library.values.sorted {
            if $0.mandarin != $1.mandarin { return $0.mandarin }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    static let model = "eleven_flash_v2_5"

    func speech(_ clip: Clip, key: String) async throws -> Data {
        guard clip.validID, !clip.text.isEmpty, clip.text.count <= 4000, (0.7...1.2).contains(clip.speed) else {
            throw Failure("Check the voice ID, speed and preview text.")
        }
        let body = try JSONSerialization.data(withJSONObject: [
            "text": clip.text, "model_id": clip.model, "language_code": "zh", "voice_settings": ["speed": clip.speed]
        ])
        return try await send("/v1/text-to-speech/\(clip.id)", key: key,
                              query: [.init(name: "output_format", value: "mp3_44100_128")], body: body)
    }

    private func send(_ path: String, key: String, query: [URLQueryItem], body: Data? = nil) async throws -> Data {
        try Task.checkCancellation()
        guard !key.isEmpty, key.utf8.allSatisfy({ (33...126).contains($0) }) else {
            throw Failure("Check the API key for spaces or missing characters.")
        }
        var request = URLRequest(url: URL(string: "https://api.elevenlabs.io" + path)!.appending(queryItems: query))
        request.setValue(key, forHTTPHeaderField: "xi-api-key")
        request.setValue(body == nil ? "application/json" : "audio/mpeg", forHTTPHeaderField: "Accept")
        if let body {
            request.timeoutInterval = 8
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw Failure("No response from ElevenLabs.") }
        if (200...299).contains(http.statusCode) { return data }
        // Never display arbitrary response content, which could echo credentials or sample text.
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        let reason = (json?["detail"] as? [String: Any])?["status"] as? String
        if reason == "quota_exceeded" { throw Failure("ElevenLabs API credit limit reached.") }
        if http.statusCode == 402 || reason == "paid_plan_required" {
            let detail = json?["detail"] as? [String: Any]
            let message = (detail?["message"] as? String)?.lowercased() ?? ""
            if message.contains("library") || message.contains("professional voice") {
                throw Failure("This plan doesn’t support Voice Library voices via API. Choose a premade voice.", libraryRestricted: true)
            }
            throw Failure("This request requires a different ElevenLabs plan.")
        }
        switch http.statusCode {
        case 401, 403:
            let permission = body == nil ? "Voices read" : "Text to Speech"
            throw Failure("Access denied. Check the API key and its \(permission) permission.")
        case 404: throw Failure("Voice not found. Check the ID or refresh your voices.")
        case 400, 422: throw Failure("ElevenLabs rejected the request. Check the voice ID and sample.")
        case 429: throw Failure("ElevenLabs is rate limiting requests. Try again later.")
        default: throw Failure("ElevenLabs returned HTTP \(http.statusCode). Try again later.")
        }
    }
}
