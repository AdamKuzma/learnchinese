import Foundation

enum Anji: String, CaseIterable {
    case mei, bo, yu, zhou, li

    private var profile: JadeCharacter {
        switch self {
        case .mei:
            JadeCharacter(name: "王梅", age: 48, occupation: "Tea house owner",
                personality: "Wáng Méi · Warm, generous, practical and nosy. More than fifteen years behind the tea counter taught her how to tease news out of people. Cooks, gardens and trades gossip for bamboo shoots with Chen Bo. Worries about Xiaoyu like a daughter. Wants more visitors without losing the old tea house.",
                appearance: JadeAppearance(skin: .honey, hair: .knot, hairColor: .walnut, outfit: .apron, fabric: .cinnabar, trim: .pearl, accessory: .pin), speed: 0.97)
        case .bo:
            JadeCharacter(name: "陈伯", age: 67, occupation: "Retired bamboo farmer",
                personality: "Chén Bó · Patient, observant and stubborn. Lives alone near the forest after a lifetime in the bamboo hills. Reads the weather, remembers old trails, speaks in short thoughts and the occasional proverb. Shares shoots with Mei and an appreciation of old skills with Zhou. Skeptical of Li’s plans; hopes someone younger will look after the land.",
                appearance: JadeAppearance(face: .male, skin: .bronze, eyes: .onyx, hair: .crop, hairColor: .silver, outfit: .farm, fabric: .pine, trim: .gold, accessory: .beard), speed: 0.84)
        case .yu:
            JadeCharacter(name: "林小雨", age: 25, occupation: "Neighbor · Photographer",
                personality: "Lín Xiǎoyǔ · Curious, optimistic, restless, forever misplacing something. An Anji local fascinated by strangers, cameras, music, travel, food and new gadgets. Speaks quickly and changes her mind out loud. Torn between Hangzhou and family. Grumbles about Li’s repairs and Chen Bo’s rules; confides in Mei.",
                appearance: JadeAppearance(skin: .almond, eyes: .amber, hair: .pony, hairColor: .chestnut, outfit: .banbi, fabric: .lake, trim: .rose, accessory: .earrings), speed: 1.04)
        case .zhou:
            JadeCharacter(name: "周建国", age: 52, occupation: "Carpenter",
                personality: "Zhōu Jiànguó · Reserved, hardworking perfectionist with dry humor. Decades of furniture making and house repairs. Few words until the subject turns to joinery, old buildings or tools. An old friend of Chen Bo. Argues with Li over shortcuts. Hopes to find an apprentice before his hands give out.",
                appearance: JadeAppearance(face: .male, skin: .wheat, hair: .sweep, hairColor: .smoke, outfit: .vest, fabric: .persimmon, trim: .charcoal, accessory: .moustache), speed: 0.93)
        case .li:
            JadeCharacter(name: "李明", age: 39, occupation: "Property manager",
                personality: "Lǐ Míng · Organized, ambitious and careful with promises. Manages several rental homes, including Xiaoyu’s. Politely spells out costs and conditions. Loves planning renovations and budgets, often at odds with Zhou over quality and Chen Bo over development. Wants new residents and small businesses to take root.",
                appearance: JadeAppearance(face: .male, skin: .honey, eyes: .onyx, hair: .part, hairColor: .raven, outfit: .tang, fabric: .indigo, trim: .pearl, accessory: .glasses), speed: 0.95)
        }
    }

    func character(bundle: Bundle) throws -> JadeCharacter {
        var npc = profile
        guard let url = bundle.url(forResource: rawValue, withExtension: "txt", subdirectory: "Anji")
        else { throw JadeIssue("Missing dialogue for \(npc.name).") }
        let lines = try String(contentsOf: url, encoding: .utf8).split(whereSeparator: \.isNewline).map { row in
            let fields = row.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count == 3, fields.allSatisfy({ !$0.isEmpty }) else { throw JadeIssue("Incomplete line: \(row)") }
            return JadeLine(fields[0], fields[1], fields[2])
        }
        let jobs: [JadeHomeJob] = self == .zhou ? [.repair, .expand] : []
        let expected = 118 + jobs.count*6
        guard lines.count == expected else { throw JadeIssue("\(npc.name): expected \(expected) translated lines, got \(lines.count).") }
        npc.greetings = Array(lines.prefix(10))
        npc.greetings[0].firstMeeting = true
        for (i, time) in JadeTime.allCases.enumerated() { npc.greetings[i+6].period = time }
        var kinds: [JadeExchange.Kind] = [.introduction] + Array(repeating: .casual, count: 10)
            + Array(repeating: .neighbors, count: 3) + Array(repeating: .personal, count: 3) + [.work]
        let standard = kinds.count
        kinds += jobs.map { _ in .work }
        for (i, kind) in kinds.enumerated() {
            let n = 10 + i*6
            let job = i < standard ? nil : jobs[i-standard]
            let root = JadeExchange(question: lines[n], answer: lines[n+1], kind: kind, homeJob: job)
            npc.dialogue.append(root)
            for j in [n+2, n+4] {
                npc.dialogue.append(JadeExchange(question: lines[j], answer: lines[j+1], parentID: root.id,
                                                 homeJob: j == n+2 ? job : nil))
            }
        }
        if self == .li { npc.showsRentals = true }
        if self == .mei || self == .zhou {
            npc.shopEnabled = true
            let catalog: [JadeItem] = self == .mei ? [.tea, .soap] + JadeItem.farmItems : [.stool, .table, .lantern]
            npc.offers = catalog.map { item in
                var offer = item.offer
                offer.buys = JadeCrop.allCases.contains { $0.produce == item }
                offer.sells = !offer.buys
                return offer
            }
        }
        try npc.validate()
        return npc
    }

    /// Only use floor reachable from the spawn. Checking the intermediate
    /// steps catches narrow furniture footprints between tile centers.
    private static func accessible(_ map: JadeMap) -> [JadeCell] {
        var queue = [map.spawn], seen: Set<JadeCell> = [map.spawn]
        var i = 0
        while i < queue.count {
            let c = queue[i]
            i += 1
            for (dx,dy) in [(0,1),(0,-1),(1,0),(-1,0)] {
                let next = JadeCell(c.x+dx,c.y+dy)
                guard map.contains(next), !seen.contains(next), map.standable(next.centre, from: c.centre),
                      !map.gates.contains(where: { $0.rect.contains(next.centre) }) else { continue }
                if (1..<jadeUnit).allSatisfy({ step in
                    map.standable(CGPoint(x: c.centre.x + CGFloat(dx*step), y: c.centre.y + CGFloat(dy*step)))
                }) {
                    seen.insert(next)
                    queue.append(next)
                }
            }
        }
        return queue.filter { c in
            let neighbors = [JadeCell(c.x-1,c.y),JadeCell(c.x+1,c.y),JadeCell(c.x,c.y-1),JadeCell(c.x,c.y+1)]
            return c.y >= 2 && neighbors.filter { seen.contains($0) && map[$0].height == map[c].height }.count >= 3
        }
    }

    static func adding(to original: JadeWorld, active: JadeMap, art: JadeArt, bundle: Bundle) throws -> [JadeCharacter] {
        var world = original
        var candidates: [UUID: [JadeCell]] = [:]
        func location(_ tags: [String]) -> JadeMap? {
            world.maps.first { m in (m.published || m.id == active.id) &&
                tags.contains { m.name.localizedCaseInsensitiveContains($0) } }
        }
        let village = location(["village", "willow creek", "柳溪", "村"]) ?? active
        let tea = location(["tea house", "teahouse", "茶楼", "茶馆"]) ?? village
        let garden = location(["garden","菜园","竹园"]) ?? village
        let home = location(["小雨家", "Xiaoyu’s rental", "Xiaoyu's house"])
        let office = location(["office", "中介", "房产"]) ?? village
        for role in allCases {
            var npc = try role.character(bundle: bundle)
            guard !world.characters.contains(where: { $0.name == npc.name }) else { continue }
            var shifts: [(JadeMap,[JadeTime])]
            switch role {
            case .mei: shifts = [(tea, JadeTime.allCases)]
            case .bo: shifts = garden.id == village.id ? [(village, JadeTime.allCases)] :
                [(garden,[.morning,.midday]), (village,[.golden,.night])]
            case .yu: shifts = home.map { [(village,[.morning,.midday]), (tea,[.golden]), ($0,[.night])] }
                ?? [(village,[.morning,.midday,.night]), (tea,[.golden])]
            case .zhou: shifts = [(location(["workshop", "木工"]) ?? village, JadeTime.allCases)]
            case .li: shifts = home.map { [(office,[.morning,.midday,.night]), ($0,[.golden])] }
                ?? [(office, JadeTime.allCases)]
            }
            for (map, times) in shifts {
                if candidates[map.id] == nil { candidates[map.id] = accessible(map) }
                let others = world.characters.flatMap(\.schedule).filter { $0.mapID == map.id && times.contains($0.time) }
                let clear = candidates[map.id, default: []].filter { c in
                    times.allSatisfy { world.placementIssue(c, in: map, at: $0, excluding: npc.id) == nil }
                }
                let spaced = clear.filter { c in
                    let body = JadeResident(character: npc, cell: c).bounds.insetBy(dx: 5, dy: 5)
                    return others.allSatisfy { abs(c.x-$0.cell.x) + abs(c.y-$0.cell.y) >= 4 }
                        && !map.objects.contains { obj in
                            guard obj.point.y > c.centre.y, obj.layer != .ground, let entry = art.entries[obj.asset] else { return false }
                            return obj.bounds(entry).intersects(body)
                        }
                }
                let preferred = spaced.filter { c in
                    let margin = min(c.x, map.columns-1-c.x, c.y, map.rows-1-c.y)
                    guard margin >= 1, !["water", "deep_water", "soil", "crop"].contains(map[c].surface) else { return false }
                    if role == .bo && map.properties["anji"] == "lane" {
                        return (3...9).contains(c.x) && (12...13).contains(c.y)
                    }
                    if role == .bo { return margin <= 4 && map[c].surface != "soil" }
                    if map.group == "Bamboo Garden Lane" { return (3...9).contains(c.x) && (4...6).contains(c.y) }
                    if role == .yu && map.id == village.id { return map[c].surface == "path" }
                    return margin >= 2
                }
                let inset = spaced.filter { $0.x > 0 && $0.x < map.columns-1 && $0.y < map.rows-1 }
                guard let cell = preferred.randomElement() ?? inset.randomElement() ?? spaced.randomElement() ?? clear.randomElement()
                else { throw JadeIssue("No reachable free spot for \(npc.name) on \(map.name).") }
                for time in times { npc.setShift(time, map: map, cell: cell) }
            }
            world.characters.append(npc)
        }
        return world.characters
    }
}

extension Studio {
    /// Generate a separate editable project; never autosave added streets over
    /// a user's working map or silently change its publication choices.
    func openAnjiVillage(bundle: Bundle = .main) throws {
        guard flush() else { return }
        var next = try StarterWorld.anji(art, bundle: bundle)
        next.isPublication = nil
        replace(next)
        libraryTab = 2
    }

    func addAnji(bundle: Bundle = .main) throws {
        guard canEdit(.characters) else { throw JadeIssue("Show and unlock Characters first.") }
        let cast = try Anji.adding(to: world, active: map, art: art, bundle: bundle)
        let count = cast.count - world.characters.count
        guard count > 0 else { status = "All five Anji villagers are already here."; return }
        change { $0.characters = cast }
        libraryTab = 2
        status = "Added \(count) Anji villagers · Edit their shifts in Schedule"
    }
}
