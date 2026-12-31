//
//  VillageVoiceTests.swift
//  LearnChineseTests
//
//  The village game's recorded voices: every line a character can say should have a clip in the bundle.
//  The script is found by exploring the story, so new dialogue shows up here without being listed by hand.
//

import AVFoundation
import Foundation
import Testing
@testable import LearnChinese

@MainActor
struct VillageVoiceTests {
    @Test func stageDirectionsAreNotPartOfTheClipKey() {
        #expect(VillageVoiceClips.key("（打电话）喂？", as: .wang) == VillageVoiceClips.key("喂？", as: .wang))
        #expect(VillageVoiceClips.key("喂？", as: .wang) != VillageVoiceClips.key("喂？", as: .lin))
        #expect(VillageVoiceClips.key("（笑）", as: .wang) == nil)
    }

    @Test func theScriptCoversEveryCharacterAndWord() {
        let script = VillageScriptExplorer.spokenLines()
        let speakers = Set(script.map(\.speaker))
        #expect(speakers == Set(VillageSpeaker.allCases.map(\.rawValue)))

        let narrated = Set(script.filter { $0.speaker == VillageSpeaker.narrator.rawValue }.map(\.text))
        for word in VillageVocabulary.all {
            #expect(narrated.contains(word.hanzi), "\(word.hanzi) is never read out")
        }
    }

    /// Set VILLAGE_VOICE_DUMP to a file path (TEST_RUNNER_VILLAGE_VOICE_DUMP for xcodebuild) to write the script out
    /// for Tools/VillageVoice, which turns it into recordings.
    @Test func everySpokenLineHasARecording() throws {
        let script = VillageScriptExplorer.spokenLines()
        if let path = ProcessInfo.processInfo.environment["VILLAGE_VOICE_DUMP"] {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
            try encoder.encode(script).write(to: URL(fileURLWithPath: path))
        }

        var missing: [String] = []
        for line in script {
            guard let speaker = VillageSpeaker(rawValue: line.speaker) else { continue }
            if VillageVoiceClips.url(for: line.text, as: speaker) == nil {
                missing.append("\(line.speaker): \(line.text)")
            }
        }
        #expect(missing.isEmpty, "\(missing.count) of \(script.count) lines have no recording, e.g. \(missing.prefix(5))")
    }

    @Test func everyRecordingBelongsToALine() {
        let script = Set(VillageScriptExplorer.spokenLines().map { "\($0.speaker)|\($0.text)" })
        let stale = VillageVoiceClips.manifest.keys.filter { !script.contains($0) }.sorted()
        #expect(stale.isEmpty, "recordings nobody says any more: \(stale.prefix(5))")
    }

    @Test func everyRecordingPlays() throws {
        #expect(!VillageVoiceClips.manifest.isEmpty)
        for (line, name) in VillageVoiceClips.manifest {
            let url = try #require(Bundle.main.url(forResource: name, withExtension: "m4a"), "no file for \(line)")
            let clip = try AVAudioPlayer(contentsOf: url)
            #expect(clip.prepareToPlay(), "\(line) does not load")
            #expect(clip.duration > 0.3 && clip.duration < 20, "\(line) lasts \(clip.duration) seconds")
        }
    }
}

/// One thing the game reads out: who says it, and the words without stage directions.
struct VillageSpokenLine: Hashable, Codable {
    let speaker: String
    let text: String
}

/// Walks every branch of the story and writes down everything that can be said.
@MainActor
enum VillageScriptExplorer {
    private static var cached: [VillageSpokenLine]?

    static func spokenLines() -> [VillageSpokenLine] {
        if let cached { return cached }
        var explorer = Explorer()
        let lines = explorer.run()
        cached = lines
        return lines
    }

    private struct Explorer {
        var lines: [VillageSpokenLine] = []
        var known: Set<VillageSpokenLine> = []
        var visited: Set<String> = []

        mutating func run() -> [VillageSpokenLine] {
            collect(VillageStory.intro())

            var frontier = [VillageSession()]
            visited.insert(key(frontier[0].state))
            while let session = frontier.popLast() {
                probe(session.state)
                for next in successors(of: session) where visited.insert(key(next.state)).inserted {
                    frontier.append(next)
                }
            }

            // Words are read by the narrator when their card comes up or when they are tapped.
            for word in VillageVocabulary.all {
                record(VillageLine(speaker: .narrator, zh: word.hanzi, en: word.english))
            }
            return lines
        }

        // MARK: Writing lines down

        private mutating func record(_ line: VillageLine) {
            guard let key = VillageVoiceClips.key(line.zh, as: line.speaker) else { return }
            let text = String(key.split(separator: "|", maxSplits: 1).last ?? "")
            let entry = VillageSpokenLine(speaker: line.speaker.rawValue, text: text)
            if known.insert(entry).inserted {
                lines.append(entry)
            }
        }

        /// Everything a conversation can say, whichever answers are given.
        private mutating func collect(_ beats: [VillageBeat]) {
            for beat in beats {
                switch beat {
                case .line(let line):
                    record(line)
                case .choice(let choice):
                    record(choice.prompt)
                    for option in choice.options {
                        collect(option.then)
                    }
                case .card, .document, .effect:
                    break
                }
            }
        }

        /// Everything that could be started from this point in the story.
        private mutating func probe(_ state: VillageState) {
            for slot in VillageStory.slotMaps.keys.sorted() where VillageStory.isPresent(slot: slot, in: state) {
                collect(VillageStory.talk(to: slot, in: state))
            }
            for id in VillageMaps.ids {
                guard let map = VillageMaps.map(id) else { continue }
                let isHome = VillageStory.showsHomeLayout(map: id, in: state)
                for spot in map.spots(home: isHome) where VillageStory.isSpotPresent(map: id, spot: spot.id, in: state) {
                    collect(VillageStory.inspect(map: id, spot: spot.id, word: spot.word, in: state))
                }
                collect(VillageStory.gate(to: id, in: state) ?? [])
            }
        }

        // MARK: Moving the story on

        private func successors(of session: VillageSession) -> [VillageSession] {
            let state = session.state
            var results: [VillageSession] = []

            for target in VillageStory.targets(in: state) {
                var next = session
                switch target {
                case .npc(let slot):
                    next.talk(to: slot)
                case .spot(let mapID, let id):
                    let isHome = VillageStory.showsHomeLayout(map: mapID, in: state)
                    let word = VillageMaps.map(mapID)?.spots(home: isHome).first { $0.id == id }?.word
                    next.inspect(map: mapID, spot: id, word: word)
                case .anySpot(let mapID):
                    let isHome = VillageStory.showsHomeLayout(map: mapID, in: state)
                    let spot = VillageMaps.map(mapID)?.spots(home: isHome).first {
                        $0.word != nil && !state.inspected.contains("\(mapID).\($0.id)")
                            && VillageStory.isSpotPresent(map: mapID, spot: $0.id, in: state)
                    }
                    guard let spot else { continue }
                    next.inspect(map: mapID, spot: spot.id, word: spot.word)
                case .zone(let mapID, let id):
                    guard let zone = VillageMaps.map(mapID)?.zones.first(where: { $0.id == id }) else { continue }
                    next.enterZone(map: mapID, zone: zone.id, word: zone.word)
                }
                results += endings(of: next)
            }

            // Talking to people out of turn can move the story too.
            for slot in VillageStory.slotMaps.keys.sorted() where VillageStory.isPresent(slot: slot, in: state) {
                var next = session
                next.talk(to: slot)
                results += endings(of: next)
            }
            return results
        }

        /// Plays a conversation once for every way its open questions can be answered, and returns the story
        /// as it stands after every step: the game saves as it goes, so quitting halfway leaves it there.
        private func endings(of session: VillageSession, depth: Int = 0) -> [VillageSession] {
            var session = session
            var stops: [VillageSession] = []
            var steps = 0
            while let current = session.current {
                steps += 1
                guard steps < 500, depth < 12 else { return stops }
                stops.append(VillageSession(state: session.state))
                guard case .choice(let choice) = current else {
                    session.advance()
                    continue
                }
                let open = choice.options.indices.filter { !choice.closed.contains($0) }
                switch choice.style {
                case .quiz:
                    guard let index = open.first(where: { choice.options[$0].isCorrect }) else { return stops }
                    session.choose(index)
                case .topics:
                    guard let index = open.first else { return stops }
                    session.choose(index)
                case .pick:
                    return stops + open.flatMap { index -> [VillageSession] in
                        var branch = session
                        branch.choose(index)
                        return endings(of: branch, depth: depth + 1)
                    }
                }
            }
            return stops + [session]
        }

        /// The parts of the state the story reads; where the player stands and what they got wrong do not change a line.
        private func key(_ state: VillageState) -> String {
            [
                "\(state.quest)",
                state.flags.map(\.rawValue).sorted().joined(separator: ","),
                state.apartment?.rawValue ?? "-",
                "\(state.rent)/\(state.deposit)/\(state.leaseMonths)",
                state.furnished ? "f" : "-",
                state.inspected.sorted().joined(separator: ","),
                state.removed.sorted().joined(separator: ","),
                state.finished ? "done" : "-",
                state.endingSeen ? "seen" : "-"
            ].joined(separator: "|")
        }
    }
}
