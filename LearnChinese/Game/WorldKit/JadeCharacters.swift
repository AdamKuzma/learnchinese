import CoreGraphics
import Foundation

/// No shift for a time of day means the character is off duty. Positions
/// belong to the character, so moving one never leaves a duplicate on a map.
struct JadeShift: Codable, Equatable {
    var time: JadeTime
    var mapID: UUID
    var cell: JadeCell
}

struct JadeLine: Codable, Equatable, Identifiable {
    var id = UUID()
    var text: String
    var pinyin: String
    var english: String
    var firstMeeting: Bool?
    var period: JadeTime?

    init(_ text: String = "", _ pinyin: String = "", _ english: String = "") {
        self.text = text
        self.pinyin = pinyin
        self.english = english
    }

    /// Split at display time so saved worlds and dialogue branches stay intact.
    var speechPages: [JadeLine] {
        let sentences = Self.sentences(text)
        guard sentences.count > 2 else { return [self] }
        let count = (sentences.count + 1) / 2
        let groups = stride(from: 0, to: sentences.count, by: 2).map {
            sentences[$0..<min($0 + 2, sentences.count)].joined()
        }
        // A Chinese comma often becomes a full stop in English. When counts
        // differ, distribute extra sentences by clause count, not character count.
        func aligned(_ value: String) -> [String] {
            let parts = Self.sentences(value)
            let weights = groups.indices.map { i in
                let base = min(2, sentences.count - i * 2)
                return base + (parts.count > sentences.count ? groups[i].filter { "，,；;".contains($0) }.count : 0)
            }
            let total = max(1, weights.reduce(0, +))
            var start = 0, progress = 0
            return groups.indices.map { i in
                progress += weights[i]
                let target = Int((Double(progress * parts.count) / Double(total)).rounded())
                let remaining = count - i - 1
                let end = parts.count < count ? min(i + 1, parts.count) :
                    min(parts.count - remaining, max(start + 1, target))
                defer { start = end }
                return parts[start..<end].joined().trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        let romanized = aligned(pinyin), translations = aligned(english)
        return groups.indices.map { i in
            var page = self
            page.text = groups[i].trimmingCharacters(in: .whitespacesAndNewlines)
            page.pinyin = romanized[i]
            page.english = translations[i]
            return page
        }
    }

    private static func sentences(_ value: String) -> [String] {
        var result: [String] = []
        var current = ""
        var ended = false
        for index in value.indices {
            let char = value[index]
            let next = value.index(after: index)
            let decimal = char == "." && current.last?.isNumber == true && next < value.endIndex && value[next].isNumber
            let punctuation = "。！？!?.".contains(char) && !decimal
            if ended && !punctuation && !"”’」』）)\"".contains(char) && !char.isWhitespace {
                result.append(current)
                current = ""
                ended = false
            }
            current.append(char)
            if punctuation { ended = true }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}

struct JadeExchange: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, CaseIterable {
        case introduction = "First encounter", casual = "Everyday", neighbors = "Villagers"
        case personal = "Personal", work = "Occupation"
    }
    var id = UUID()
    var question = JadeLine()
    var answer = JadeLine()
    var parentID: UUID?
    var kind: Kind?
    var homeJob: JadeHomeJob?
}

struct JadeCharacter: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var age = 26
    var occupation = ""
    var personality = ""
    var appearance = JadeAppearance()
    var voiceID = ""
    var speed = 1.0
    var greetings = [JadeLine("你好！")]
    var dialogue: [JadeExchange] = []
    var shopEnabled = false
    var offers = JadeItem.farmItems.map { $0.offer }
    var showsRentals: Bool?
    var schedule: [JadeShift] = []

    func shift(_ time: JadeTime) -> JadeShift? { schedule.first { $0.time == time } }

    mutating func setShift(_ time: JadeTime, map: JadeMap?, cell: JadeCell) {
        schedule.removeAll { $0.time == time }
        if let map { schedule.append(JadeShift(time: time, mapID: map.id, cell: cell)) }
    }

    mutating func removeBranch(_ id: UUID) {
        var removed: Set<UUID> = [id]
        // Parents always precede their follow-ups in the serialized dialogue.
        dialogue.removeAll { line in
            if let parent = line.parentID, removed.contains(parent) { removed.insert(line.id) }
            return removed.contains(line.id)
        }
    }

    func validate() throws {
        func empty(_ text: String) -> Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !empty(name) else { throw JadeIssue("Give the character a name.") }
        guard (0...120).contains(age), (0.7...1.2).contains(speed) else {
            throw JadeIssue("\(name): check age and voice speed.")
        }
        guard !voiceID.hasPrefix("sk_"), voiceID.count <= 128,
              voiceID.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else {
            throw JadeIssue("Enter a voice ID in Voice, not a key or a URL.")
        }
        guard !greetings.isEmpty, Set(greetings.map(\.id)).count == greetings.count,
              !greetings.contains(where: { empty($0.text) }) else {
            throw JadeIssue("\(name): add a greeting or remove blank greetings.")
        }
        var seen = Set<UUID>()
        for exchange in dialogue {
            guard exchange.parentID.map(seen.contains) ?? true, seen.insert(exchange.id).inserted,
                  !empty(exchange.question.text), !empty(exchange.answer.text) else {
                throw JadeIssue("\(name): check dialogue connections and fill in both sides of each exchange.")
            }
        }
        guard Set(schedule.map(\.time)).count == schedule.count else {
            throw JadeIssue("\(name): choose just one place per time of day.")
        }
        guard Set(offers.map(\.item)).count == offers.count, Set(offers.map(\.id)).count == offers.count,
              offers.allSatisfy({ $0.valid }), !shopEnabled || offers.contains(where: { $0.buys || $0.sells }) else {
            throw JadeIssue("\(name): enable at least one trade, use positive prices and check stock and limits.")
        }
    }
}

/// Progress belongs to the current game, never the editable map. Old characters
/// without topic metadata keep their original, unrestricted dialogue trees.
struct JadeEncounters: Codable {
    private var visits: [UUID: Int] = [:]
    private var lastPeriod: [UUID: JadeTime] = [:]
    private var repeatIndex: [UUID: Int] = [:]

    mutating func meet(_ npc: JadeCharacter, at time: JadeTime) -> (JadeLine, [JadeExchange]) {
        let visit = visits[npc.id, default: 0]
        let changed = lastPeriod[npc.id] != time
        visits[npc.id] = visit+1
        lastPeriod[npc.id] = time
        let ordinary = npc.greetings.filter { $0.firstMeeting != true && $0.period == nil }
        let timed = npc.greetings.first { $0.period == time }
        let greeting: JadeLine
        if visit == 0, let intro = npc.greetings.first(where: { $0.firstMeeting == true }) {
            greeting = intro
        } else if let timed, changed || visit % 3 == 1 || ordinary.isEmpty {
            greeting = timed
        } else if !ordinary.isEmpty {
            greeting = ordinary[repeatIndex[npc.id, default: 0] % ordinary.count]
            repeatIndex[npc.id, default: 0] += 1
        } else { greeting = npc.greetings.first ?? JadeLine("你好！") }

        let roots = npc.dialogue.filter { $0.parentID == nil }
        var choices = roots.filter { $0.kind == nil || $0.kind == .work }
        if visit == 0 {
            let intros = roots.filter { $0.kind == .introduction }
            if !intros.isEmpty { return (greeting, intros + choices) }
        }
        func cycle(_ kind: JadeExchange.Kind, from start: Int, count: Int) -> [JadeExchange] {
            let pool = roots.filter { $0.kind == kind }
            guard visit >= start, !pool.isEmpty else { return [] }
            return (0..<min(count, pool.count)).map { pool[((visit-start)*count + $0) % pool.count] }
        }
        choices += cycle(.casual, from: visit == 0 ? 0 : 1, count: 2)
        choices += cycle(.neighbors, from: 2, count: 1)
        choices += cycle(.personal, from: 3, count: 1)
        return (greeting, choices)
    }
}

struct JadeResident: Identifiable {
    let character: JadeCharacter
    var point: CGPoint
    var facing = "down"
    var frame = -1

    init(character: JadeCharacter, cell: JadeCell) {
        self.character = character
        self.point = cell.centre
    }

    var cell: JadeCell { JadeCell(at: point) }
    var id: UUID { character.id }
    var bounds: CGRect { CGRect(x: point.x.rounded()-13, y: point.y.rounded()-40, width: 26, height: 40) }
}

extension JadeWorld {
    func residents(in map: JadeMap, time: JadeTime) -> [JadeResident] {
        characters.compactMap { npc in
            guard let shift = npc.shift(time), shift.mapID == map.id else { return nil }
            return JadeResident(character: npc, cell: shift.cell)
        }
    }

    func placementIssue(_ cell: JadeCell, in map: JadeMap, at time: JadeTime, excluding id: UUID) -> String? {
        guard map.contains(cell), map.standable(cell.centre) else { return "Choose a walkable tile." }
        guard cell != map.spawn, !map.gates.contains(where: { $0.rect.contains(cell.centre) }) else {
            return "Keep the spawn and travel zones clear."
        }
        for source in maps {
            for gate in source.gates where gate.destination == map.id {
                if cell.x >= gate.arrival.x && cell.x < gate.arrival.x + gate.arrivalColumns &&
                    cell.y >= gate.arrival.y && cell.y < gate.arrival.y + gate.arrivalRows {
                    return "Keep the arrival tile clear."
                }
            }
        }
        if let other = residents(in: map, time: time).first(where: { $0.id != id && $0.cell == cell }) {
            return "\(other.character.name) is already here during \(time.rawValue.lowercased())."
        }
        return nil
    }

    func checkCharacters(placements: Bool) throws {
        guard Set(characters.map(\.id)).count == characters.count else { throw JadeIssue("Duplicate character ID.") }
        for npc in characters {
            try npc.validate()
            for shift in npc.schedule {
                guard let target = map(shift.mapID), target.contains(shift.cell) else {
                    throw JadeIssue("\(npc.name): missing location for \(shift.time.rawValue).")
                }
                if placements, let issue = placementIssue(shift.cell, in: target, at: shift.time, excluding: npc.id) {
                    throw JadeIssue("\(npc.name) · \(target.name) · \(shift.time.rawValue): \(issue)")
                }
            }
        }
    }
}
