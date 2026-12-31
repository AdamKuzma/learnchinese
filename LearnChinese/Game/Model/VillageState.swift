//
//  VillageState.swift
//  LearnChinese
//
//  Everything the village game remembers between launches.
//

import Foundation

nonisolated struct VillageState: Codable, Equatable, Sendable {
    /// The quest the player is on, 1...10. 11 once everything is done.
    var quest = 1
    var flags: Set<VillageFlag> = []

    var apartment: VillageApartment?
    var rent = 0
    var deposit = 0
    var leaseMonths = 12
    var furnished = false

    /// Vocabulary collected so far, oldest first.
    var learned: [String] = []
    /// "<map>.<spot>" for every object looked at.
    var inspected: Set<String> = []
    /// "<map>.<spot>" for props that are gone: unpacked boxes, swept dust.
    var removed: Set<String> = []
    /// Wrong quiz answers per quest number.
    var mistakes: [Int: Int] = [:]

    var mapID = "village"
    var x = 76.0
    var y = 192.0
    var facing = "right"

    var introSeen = false
    var finished = false
    var endingSeen = false

    func has(_ flag: VillageFlag) -> Bool {
        flags.contains(flag)
    }

    var hasSigned: Bool { has(.q7Sign) }

    /// The apartment the player has the keys to.
    var home: VillageApartment? { hasSigned ? apartment : nil }

    func inspectedCount(in mapID: String) -> Int {
        inspected.filter { $0.hasPrefix(mapID + ".") }.count
    }

    func removedCount(matching prefix: String) -> Int {
        guard let home else { return 0 }
        return removed.filter { $0.hasPrefix("\(home.mapID).\(prefix)") }.count
    }

    /// Three stars for a quest without mistakes, two for one or two slips, one otherwise.
    func stars(for quest: Int) -> Int {
        switch mistakes[quest, default: 0] {
        case 0: 3
        case 1...2: 2
        default: 1
        }
    }
}

nonisolated enum VillageSave {
    static let key = "village.save.v1"

    static func load(from defaults: UserDefaults = .standard) -> VillageState? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(VillageState.self, from: data)
    }

    static func store(_ state: VillageState, in defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: key)
    }

    static func clear(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }
}
