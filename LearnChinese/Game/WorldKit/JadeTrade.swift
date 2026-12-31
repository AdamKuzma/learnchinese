import Foundation

enum JadeItem: String, CaseIterable, Codable {
    case leek, cabbage, carrot, potato, leekSeed, cabbageSeed, carrotSeed, potatoSeed
    case tea, soap, stool, table, lantern

    static let farmItems: [Self] = [.leek, .cabbage, .carrot, .potato, .leekSeed, .cabbageSeed, .carrotSeed, .potatoSeed]

    private var details: (name: String, chinese: String, pinyin: String, price: Int, payout: Int, stock: Int) {
        switch self {
        case .leek:       ("Chinese leek", "韭菜", "jiǔcài", 6, 4, 8)
        case .cabbage:    ("Cabbage", "白菜", "báicài", 10, 7, 5)
        case .carrot:     ("Carrot", "胡萝卜", "húluóbo", 8, 5, 10)
        case .potato:     ("Potato", "土豆", "tǔdòu", 5, 3, 12)
        case .leekSeed:   ("Leek seeds", "韭菜种子", "jiǔcài zhǒngzi", 2, 1, 10)
        case .cabbageSeed:("Cabbage seeds", "白菜种子", "báicài zhǒngzi", 4, 2, 8)
        case .carrotSeed: ("Carrot seeds", "胡萝卜种子", "húluóbo zhǒngzi", 3, 2, 12)
        case .potatoSeed: ("Seed potato", "种薯", "zhǒngshǔ", 2, 1, 6)
        case .tea:        ("Green tea", "绿茶", "lǜchá", 8, 4, 15)
        case .soap:       ("Soap", "肥皂", "féizào", 3, 1, 10)
        case .stool:      ("Wooden stool", "木凳", "mùdèng", 14, 7, 5)
        case .table:      ("Elm table", "榆木桌", "yúmù zhuō", 36, 18, 2)
        case .lantern:    ("Red lantern", "红灯笼", "hóng dēnglong", 9, 4, 6)
        }
    }
    var name: String { details.name }
    var chinese: String { details.chinese }
    var pinyin: String { details.pinyin }
    var offer: JadeOffer {
        JadeOffer(item: self, price: details.price, payout: details.payout, stock: details.stock)
    }
}

enum JadeHomeJob: String, Codable, CaseIterable {
    case repair, expand
    var price: Int { self == .repair ? 8 : 24 }
}

enum JadeRental: String, CaseIterable, Codable {
    case garden = "小院 · Garden cottage", street = "临街公寓 · Street flat"
    var rent: Int { self == .garden ? 45 : 30 }
    var deposit: Int { self == .garden ? 15 : 10 }
    var total: Int { rent + deposit }

    func room(art: JadeArt, returningTo player: JadeWalker, completed: JadeHomeJob? = nil) -> JadeMap {
        let garden = self == .garden
        let width = garden ? 16 : 11
        let extra = completed == .expand ? 5 : 0
        var room = JadeMap(rawValue, columns: width+extra, rows: 10, base: garden ? "wood" : "parquet")
        room.interior = JadeInterior(wall: garden ? "a_inside_tea" : "a_inside_ivory", ambientLight: 0.55)
        room.spawn = JadeCell(width/2, 7)
        room.gates = [JadeGate(cell: JadeCell(width/2,9), destination: player.mapID, arrival: JadeCell(at: player.point))]
        func place(_ id: String, _ x: Int, _ y: Int) {
            if let asset = art.entries[id] { room.objects.append(JadeObject(asset, at: JadeCell(x,y).base)) }
        }
        place("room_window_silk", 3, 1)
        place("i_bed_bamboo", 2, 5)
        place("i_bookcase", width-2, 3)
        place("i_rug_red", width/2, 6)
        place("i_floor_lamp", 1, 8)
        place("i_tea_cabinet", width/2, 3)
        if garden {
            place("room_window_panorama", 10, 1)
            place("i_sofa_jade", 12, 5)
            place("i_coffee_table", 12, 7)
            place("i_bonsai", 10, 5)
        }
        if completed == nil {
            for x in 2...4 { room[JadeCell(x,6)].surface = room.base + "_worn" }
        }
        if extra > 0 {
            for y in [2,3,4,8,9] { room[JadeCell(width-1,y)].partition = true }
            place("room_window_pearl",width+2,1)
            place("i_writing_desk",width+2,3)
            place("i_chair_back",width+2,4)
            place("i_rug_jade",width+2,7)
            place("i_floor_lamp",width+3,8)
        }
        return room
    }
}

/// Flags are from the merchant's perspective. Stock is the opening quantity;
/// a sell-back replenishes stock but does not undo a merchant's buying quota.
struct JadeOffer: Identifiable, Codable, Equatable {
    var id = UUID()
    var item: JadeItem
    var sells = true
    var buys = true
    var price: Int
    var payout: Int
    var stock: Int
    var unlimited = false
    var buyLimit: Int? = nil

    var valid: Bool {
        (1...99999).contains(price) && (1...99999).contains(payout) &&
            (0...9999).contains(stock) && (1...9999).contains(buyLimit ?? 1)
    }
}

/// One per play session, never serialized into the authored world.
struct JadeBag: Codable {
    private(set) var coins = 100
    private(set) var quest = JadeQuest()

    mutating func questReply(_ question: String, npc: JadeCharacter, after reply: String?) -> String? {
        let produce = quest.giftCrop?.produce
        if question == "harvestAsk" {
            guard let produce, count(produce) > 0 else { return nil }
        }
        let answer = quest.answer(question, npc: npc.questName, after: reply, coins: &coins)
        if answer == "mei" { contents[.leekSeed, default: 0] += 3 }
        if answer == "gift", let produce { contents[produce, default: 0] -= 1 }
        return answer
    }

    mutating func inspect(_ name: String) -> String? { quest.inspect(name) }
    mutating func collect(_ name: String) -> Bool { quest.collect(name) }
    private(set) var pickedUp: Set<UUID>?

    mutating func migratePickups(from yard: JadeMap, locations: JadeQuestMaps.Locations) {
        var ids = pickedUp ?? []
        for (id, point) in locations.originalPickups {
            if !yard.objects.contains(where: { $0.point == point && $0.material != nil }) {
                ids.insert(id)
            }
        }
        pickedUp = ids
    }

    mutating func pickUp(_ item: JadeObject, player: JadeWalker, map: inout JadeMap) -> Bool {
        guard map.id == player.mapID, let name = item.material,
              let index = map.objects.firstIndex(where: { $0.id == item.id }),
              pickedUp?.contains(item.id) != true,
              hypot(item.target.x-player.point.x, item.target.y-player.point.y) < 36,
              collect(name) else { return false }
        map.objects.remove(at: index)
        if pickedUp == nil { pickedUp = [] }
        pickedUp?.insert(item.id)
        return true
    }

    mutating func furnish() { quest.furnish() }
    private(set) var rental: JadeRental?
    private(set) var completedJob: JadeHomeJob?

    var nextJob: JadeHomeJob? {
        guard rental != nil else { return nil }
        switch completedJob {
        case nil: return .repair
        case .repair: return .expand
        case .expand: return nil
        }
    }

    mutating func commission(_ job: JadeHomeJob) throws {
        guard job == nextJob else { throw JadeIssue("This job isn't available for your home.") }
        guard coins >= job.price else { throw JadeIssue("Not enough gold.") }
        coins -= job.price
        completedJob = job
    }

    mutating func rent(_ home: JadeRental, from manager: JadeCharacter) throws {
        guard manager.showsRentals == true, rental == nil else { throw JadeIssue("Lease unavailable.") }
        guard coins >= home.total else { throw JadeIssue("Not enough gold.") }
        coins -= home.total
        rental = home
    }
    private var contents: [JadeItem: Int] = [.leek: 2, .cabbage: 1, .carrot: 2, .potato: 1]
    private struct Ledger: Codable {
        var purchased = 0
        var sold = 0
    }
    private var shops: [UUID: [JadeItem: Ledger]] = [:]
    private(set) var fields: [UUID: JadeField] = [:]
    private(set) var selectedSeed: JadeCrop?

    init(world: JadeWorld? = nil, now: TimeInterval = Date.timeIntervalSinceReferenceDate) {
        for crop in JadeCrop.allCases { contents[crop.seed] = 1 }
        for map in world?.maps ?? [] { fields[map.id] = JadeField(map: map, now: now) }
    }

    mutating func resumeFields(in world: JadeWorld, savedAt: TimeInterval, now: TimeInterval) {
        let saved = fields
        fields.removeAll()
        for map in world.maps {
            var field = JadeField(map: map, now: now)
            if let previous = saved[map.id] {
                field.resume(previous, on: map, paused: now - savedAt)
            }
            fields[map.id] = field
        }
    }

    func count(_ item: JadeItem) -> Int { contents[item, default: 0] }

    func plant(in map: JadeMap, at cell: JadeCell) -> JadePlant? { fields[map.id]?.plants[cell] }

    mutating func select(_ crop: JadeCrop?) {
        selectedSeed = crop.flatMap { count($0.seed) > 0 ? $0 : nil }
    }

    /// Both pointer and keyboard actions check the live tile and stock here.
    @discardableResult
    mutating func tend(_ cell: JadeCell, in map: JadeMap, player: JadeWalker, art: JadeArt,
                       now: TimeInterval) throws -> String {
        guard player.canTend(cell, in: map) else { throw JadeIssue("Stand on or beside rich soil.") }
        if fields[map.id] == nil { fields[map.id] = JadeField(map: map, now: now) }
        if let plant = plant(in: map, at: cell) {
            guard plant.stage(at: now) == 4 else { throw JadeIssue("Still growing.") }
            fields[map.id]?.plants[cell] = nil
            contents[plant.crop.produce, default: 0] += 1
            quest.harvested(plant.crop)
            return "+1 \(plant.crop.produce.name)"
        }
        guard let crop = selectedSeed, count(crop.seed) > 0 else { throw JadeIssue("Select seeds in your bag.") }
        guard let asset = art.entries[crop.asset(0)] else { throw JadeIssue("Crop artwork missing.") }
        fields[map.id]?.plants[cell] = JadePlant(crop: crop, planted: now, object: JadeObject(asset, at: cell.base))
        contents[crop.seed, default: 0] -= 1
        if count(crop.seed) == 0 { selectedSeed = nil }
        return "Planted · \(crop.produce.name)"
    }

    func remaining(_ offer: JadeOffer, at npc: JadeCharacter) -> Int {
        let ledger = shops[npc.id]?[offer.item] ?? Ledger()
        return offer.unlimited ? .max : max(0, offer.stock + ledger.sold - ledger.purchased)
    }

    func quota(_ offer: JadeOffer, at npc: JadeCharacter) -> Int? {
        offer.buyLimit.map { max(0, $0 - (shops[npc.id]?[offer.item]?.sold ?? 0)) }
    }

    mutating func trade(_ offer: JadeOffer, at npc: JadeCharacter, buying: Bool) throws {
        guard npc.shopEnabled, offer.valid, npc.offers.contains(offer) else { throw JadeIssue("Offer unavailable.") }
        if buying {
            guard offer.sells else { throw JadeIssue("Not for sale.") }
            guard remaining(offer, at: npc) > 0 else { throw JadeIssue("Sold out.") }
            guard coins >= offer.price else { throw JadeIssue("Not enough gold.") }
            coins -= offer.price
            contents[offer.item, default: 0] += 1
            shops[npc.id, default: [:]][offer.item, default: Ledger()].purchased += 1
        } else {
            guard offer.buys else { throw JadeIssue("\(npc.name) doesn't buy this item.") }
            guard count(offer.item) > 0 else { throw JadeIssue("None left in your bag.") }
            guard quota(offer, at: npc) != 0 else { throw JadeIssue("This merchant has bought enough for now.") }
            coins += offer.payout
            contents[offer.item, default: 0] -= 1
            quest.sold(offer.item)
            if selectedSeed?.seed == offer.item && count(offer.item) == 0 { selectedSeed = nil }
            shops[npc.id, default: [:]][offer.item, default: Ledger()].sold += 1
        }
    }
}
