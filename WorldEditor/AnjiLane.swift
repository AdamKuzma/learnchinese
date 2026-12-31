import Foundation

/// A normal, editable neighborhood. Only the two road cells on the source
/// map acquire a connection; no existing art, terrain or draft is replaced.
enum AnjiLane {
    static func install(in world: inout JadeWorld, art: JadeArt) throws {
        guard !world.maps.contains(where: { $0.properties["anji"] == "lane" }) else { return }
        guard let index = world.maps.firstIndex(where: { $0.id == world.start }) else { throw JadeIssue("Missing village.") }
        let village = world.maps[index]
        let edge = village.columns - 1
        let existing = world.characters.flatMap(\.schedule).filter { $0.mapID == village.id }
        let entry = (0..<(village.rows-1)).first { y in
            [y,y+1].allSatisfy { row in
                let c = JadeCell(edge,row)
                return village[c].surface == "path" && village.standable(c.centre) &&
                    !village.gates.contains { $0.rect.contains(c.centre) } && !existing.contains { $0.cell == c }
            }
        }
        guard let entry else { throw JadeIssue("Anji Lane needs two free path tiles on the east edge of the starting map.") }
        var lane = JadeMap("竹园巷 · Bamboo Garden Lane", columns: 30, rows: 19)
        lane.spawn = JadeCell(2,10)
        lane.properties["anji"] = "lane"
        let road = JadeGate(cell: JadeCell(edge,entry), rows: 2, destination: lane.id,
                            arrival: JadeCell(0,10), matchTiles: true, returnID: UUID())
        lane.gates = [road.reverse(from: village.id)!]
        func stamp(_ key: String, _ x: Int, _ y: Int, _ map: inout JadeMap, depth: Double = 0, label: String = "") throws {
            guard let asset = art.entries[key] else { throw JadeIssue("Missing neighborhood sprite: \(key)") }
            var object = JadeObject(asset, at: JadeCell(x,y).base)
            object.depth = depth
            object.interaction = label
            map.objects.append(object)
        }
        for x in 0..<lane.columns {
            for y in 0..<lane.rows {
                let c = JadeCell(x,y)
                if y < 4 || y >= 17 || x > 27 { lane[c].surface = "moss" }
                if y == 10 || y == 11 || (x == 14 && y > 11) { lane[c].surface = "path" }
                if (3...9).contains(x) && (14...16).contains(y) { lane[c].surface = "soil" }
            }
        }
        for x in 0..<15 {
            try stamp(["n_bamboo_grove","n_elm","n_pine_cloud"][x%3], x*2, 2+x%2, &lane)
            try stamp(["n_camphor","n_bamboo","n_mandarin"][x%3], x*2, 19+x%2, &lane)
        }
        for x in 2...10 { try stamp("a_fence_bamboo", x, 17, &lane) }
        for x in [3,5,7,9] { try stamp(x < 6 ? "n_crop_scallion" : "n_crop_napa", x, 15, &lane) }
        for (key,x,y) in [
            ("s_sign_fork",1,9), ("n_bamboo",0,7), ("s_crates",2,8), ("n_log",7,8),
            ("n_cherry",9,7), ("n_hydrangea",10,8), ("s_bicycle_flowers",12,8),
            ("s_lantern_post",17,9), ("n_maple_gold",19,7), ("s_mailbox_red",22,8),
            ("n_pot_peony",26,8), ("n_bamboo_grove",28,7), ("n_pine",28,15),
            ("s_well",11,15), ("s_barrel_water",1,14), ("s_table_tea",20,15),
            ("s_stool_cane",19,15), ("s_stool_cane",21,15), ("s_bench_oak",24,13),
            ("n_cherry_young",17,15), ("n_iris",23,16), ("n_bamboo_grove",26,17),
            ("n_hydrangea_lilac",16,17), ("s_lantern_post_double",12,13)
        ] { try stamp(key,x,y,&lane) }
        var rooms: [JadeMap] = []
        let buildings = [
            (5, "木工坊 · Carpentry workshop", "timber", "shingle", "slats", "wood"),
            (14, "房产服务处 · Property office", "ivory", "jade_hip", "ivory", "parquet"),
            (24, "小雨家 · Xiaoyu’s rental", "lime", "slate_hip", "lotus", "wood_pale")
        ]
        for (door,name,facade,roof,wall,floor) in buildings {
            for x in (door-3)...(door+3) {
                try stamp("a_roof_"+roof,x,5,&lane,depth:48)
                guard abs(x-door) < 3 else { continue }
                try stamp("a_wall_"+facade,x,7,&lane)
                for y in 5...7 { lane[JadeCell(x,y)].blocked = true }
                if abs(x-door) == 1 { try stamp("a_window_round_lit",x,7,&lane) }
                if abs(x-door) == 2 { try stamp("a_lantern",x,7,&lane) }
            }
            try stamp("a_door_cottage",door,7,&lane,label:name)
            for y in 8...9 { lane[JadeCell(door,y)].surface = "flag" }
            var room = JadeMap(name, columns: 13, rows: 10, base: floor)
            room.spawn = JadeCell(6,7)
            room.interior = JadeInterior(wall: "a_inside_"+wall, timber: .cedar, ambientLight: 0.48)
            room.published = true
            room.group = "Bamboo Garden Lane"
            lane.gates.append(JadeGate(cell: JadeCell(door,8), destination: room.id, arrival: room.spawn))
            room.gates = [JadeGate(cell: JadeCell(6,9), destination: lane.id, arrival: JadeCell(door,9))]
            let contents: [(String,Int,Int)]
            switch door {
            case 5:
                contents = [("room_window_pearl",3,1), ("room_hanging_shelf",9,1),
                    ("i_counter_double",3,4), ("i_stool",2,5), ("i_stool",4,5), ("i_tea_cabinet",10,3),
                    ("i_dining_table",9,6), ("i_chair_left",11,6), ("s_crates",1,8), ("i_chair_right",8,8)]
            case 14:
                contents = [("room_window_panorama",6,1), ("i_bookcase",2,3), ("i_bookcase",10,3),
                    ("i_rug_jade",6,6), ("i_writing_desk",6,4), ("i_chair_back",6,6),
                    ("i_sofa_jade",2,6), ("i_coffee_table",2,7), ("n_pot_bamboo",11,7)]
            default:
                contents = [("room_window_silk",3,1), ("room_hanging_fan",9,1),
                    ("i_bed_cloud",2,5), ("i_plum_vase",4,3), ("i_writing_desk",9,3),
                    ("i_chair_back",9,4), ("i_rug_red",8,7), ("i_armchair_jade",10,6),
                    ("i_tea_cabinet",2,8), ("i_bonsai",11,3)]
                room[JadeCell(4,6)].surface = "wood_pale_worn"
            }
            for (key,x,y) in contents + [("i_floor_lamp",11,8)] { try stamp(key,x,y,&room) }
            rooms.append(room)
        }
        lane.group = "Bamboo Garden Lane"
        lane.published = true
        world.maps[index].gates.append(road)
        world.maps += [lane] + rooms
    }
}
