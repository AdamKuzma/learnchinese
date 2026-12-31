import Foundation

/// The example is ordinary project data. Each roof segment, plant and chair
/// can be selected, moved or deleted exactly like a user-created object.
enum StarterWorld {
    static func anji(_ art: JadeArt, bundle: Bundle = .main) throws -> JadeWorld {
        var project = make(art)
        project.characters = []
        project.name = "Anji · Willow Creek"
        try AnjiLane.install(in: &project, art: art)
        project.characters = try Anji.adding(to: project, active: project.maps[0], art: art, bundle: bundle)
        try project.checkStructure(art: art)
        try project.checkCharacters(placements: true)
        return project
    }

    static func make(_ art: JadeArt) -> JadeWorld {
        var village = JadeMap("柳溪 · Willow Creek", columns: 34, rows: 22)
        village.group = "Riverside"
        village.published = true
        village.spawn = JadeCell(14, 12)
        var tea = JadeMap("茶楼 · Tea house", columns: 16, rows: 11, base: "wood")
        tea.group = "Interiors"
        tea.published = true
        tea.spawn = JadeCell(8, 8)
        var grove = JadeMap("竹林 · Bamboo grove", columns: 20, rows: 15, base: "moss")
        grove.group = "Riverside"
        grove.time = .morning
        village.gates = [JadeGate(cell: JadeCell(14, 9), destination: tea.id, arrival: tea.spawn)]
        tea.gates = [JadeGate(cell: JadeCell(8, 10), destination: village.id, arrival: JadeCell(14, 10))]

        func piece(_ key: String, _ x: Int, _ y: Int, _ label: String = "",
                   dx: Int = 0, dy: Int = 0, depth: Double = 0) -> JadeObject {
            guard let entry = art.builtins[key] else { preconditionFailure("Missing starter sprite: \(key)") }
            let point = CGPoint(x: x * jadeUnit + 12 + dx, y: (y + 1) * jadeUnit + dy)
            var item = JadeObject(entry, at: point)
            item.interaction = label
            item.depth = depth
            return item
        }

        func house(_ x: Int, _ y: Int, large: Bool) -> [JadeObject] {
            let half = large ? 3 : 2
            var items: [JadeObject] = []
            for i in -half...half {
                items.append(piece(large ? "a_wall_tea" : "a_wall_lime", x+i, y))
            }
            for i in (-half-1)...(half+1) {
                items.append(piece(large ? "a_roof_jade_hip" : "a_roof_slate_hip", x+i, y-2, depth: 48))
            }
            for direction in [-1, 1] {
                let col = x + direction * (half-1)
                items.append(piece(large ? "a_window_tea_lit" : "a_window_round_lit", col, y))
                items.append(piece("a_lantern", x + direction * half, y))
            }
            items.append(piece(large ? "a_door_tea_lit" : "a_door_cottage", x, y))
            items.append(piece("a_chimney_brick_smoke", x+half-1, y-3, depth: 73))
            if large {
                items.append(piece("a_sign_tea", x, y, dy: -38, depth: 39))
                items.append(piece("a_steps_stone", x, y+1))
            }
            return items
        }

        let teaHouse = house(14, 8, large: true)
        village.objects = teaHouse + house(4, 6, large: false)
        for y in 0..<village.rows {
            for x in 0..<village.columns {
                let c = JadeCell(x, y)
                var tile = JadeTile(surface: "grass")
                let bank = y < 4 ? 21 : y < 8 ? 22 : y < 15 ? 23 : y < 18 ? 22 : y < 20 ? 21 : 20
                if x < 2 || y < 3 || (x > 27 && y < 8) || y > 19 { tile.surface = "moss" }
                if (3...5).contains(x) && (7...11).contains(y) { tile.surface = "dirt" }
                if (13...15).contains(x) && y >= 8 { tile.surface = "path" }
                if (10...18).contains(x) && (8...11).contains(y) { tile.surface = "flag" }
                if (11...12).contains(y) { tile.surface = "path" }
                if (3...8).contains(x) && (14...17).contains(y) { tile.surface = "soil" }
                if (bank...bank+3).contains(x) {
                    tile.surface = (11...12).contains(y) ? "wood_bridge_h" : "water"
                }
                if (29...33).contains(x) && (0...8).contains(y) {
                    tile.height = 1
                    if y == 8 && x == 31 { tile.surface = "stairs" }
                }
                if (10...18).contains(x) && (6...8).contains(y) ||
                    (2...6).contains(x) && (4...6).contains(y) { tile.blocked = true }
                village[c] = tile
            }
        }
        let canopy = ["n_pine_cloud", "n_camphor", "n_cherry", "n_elm", "n_maple_gold", "n_pine", "n_mandarin"]
        for x in stride(from: 0, to: 34, by: 2) where x < 21 || x > 25 {
            village.objects.append(piece(canopy[x % canopy.count], x, 2 + x % 3))
        }
        for x in stride(from: 0, to: 34, by: 2) where x < 12 || (16...19).contains(x) || x > 24 {
            village.objects.append(piece(canopy[(x+3) % canopy.count], x, 21 - x % 3))
        }
        for x in 3...8 {
            for y in 14...17 {
                village.objects.append(piece(["n_crop_napa", "n_crop_scallion", "n_crop_carrot"][(x-3)/2], x, y))
            }
            village.objects.append(piece("a_fence_bamboo", x, 18))
        }
        for (key, x, y) in [
            ("n_camphor", 1, 7), ("n_bamboo_grove", 8, 7), ("n_hydrangea", 8, 8),
            ("n_cherry", 9, 9), ("n_willow", 20, 8), ("n_lotus_bank", 22, 6),
            ("n_lily_pink", 24, 3), ("n_lotus", 25, 7), ("n_iris", 23, 9),
            ("n_reeds", 26, 14), ("n_lily_white", 23, 16), ("n_lotus", 21, 19),
            ("n_lily_pads", 22, 20), ("n_reeds_thick", 20, 21), ("n_boulder_river", 25, 18),
            ("n_maple", 27, 8), ("n_bamboo", 28, 6), ("n_pine", 32, 6), ("n_bamboo_grove", 30, 4),
            ("n_rock_moss", 30, 7), ("n_shrub", 27, 9), ("n_willow_young", 27, 16),
            ("n_pot_bamboo", 11, 9), ("n_pot_peony", 17, 9), ("n_hydrangea_lilac", 18, 9),
            ("s_menu", 12, 10), ("s_lantern_post", 10, 10), ("s_lantern_post", 18, 10),
            ("s_lamp_stone", 22, 10), ("s_lamp_stone", 27, 10), ("s_bench_oak", 21, 10),
            ("s_bicycle_flowers", 6, 8), ("s_mailbox_red", 3, 8), ("s_crates", 1, 10),
            ("s_sign_fork", 9, 13), ("s_barrel_water", 2, 15), ("s_well", 10, 16),
            ("n_cherry_young", 1, 17), ("n_mandarin", 11, 19), ("n_pot_citrus", 16, 14),
            ("s_stall_bao", 18, 15), ("s_steamer", 17, 16), ("s_parasol_red", 18, 19),
            ("s_table_tea", 17, 19), ("s_stool_cane", 16, 19), ("s_lantern_post_double", 12, 17),
            ("s_stall_fruit", 29, 15), ("s_crate_orange", 28, 16), ("s_basket_peach", 30, 16),
            ("s_stall_produce", 32, 15), ("s_lantern_post", 32, 10), ("s_boat_canopy", 24, 16),
            ("n_rock_flat", 20, 14), ("n_azalea", 20, 15), ("n_cattails", 21, 17),
            ("n_shrub", 31, 18), ("n_pine_cloud", 33, 19), ("n_bamboo", 28, 20)
        ] { village.objects.append(piece(key, x, y)) }
        village.objects.append(piece("s_notice_board", 6, 10, "公告栏 · Notice board"))
        let flowers = ["n_daisies", "n_grass", "n_pebbles", "n_meadow_pink", "n_grass_sun", "n_fern_small"]
        for i in 0..<170 {
            let x = (i*37 + i/11) % 34, y = (i*19 + i/7) % 22
            guard village[JadeCell(x,y)].surface == "grass" else { continue }
            village.objects.append(piece(flowers[i % 6], x, y, dx: i % 9 - 4))
        }

        tea.interior = JadeInterior(wall: "a_inside_plum", timber: .cedar)
        for x in 0..<tea.columns where x != 8 { tea[JadeCell(x,10)].surface = "wood_dark" }
        for (id, x) in [("room_window_lake", 2), ("room_hanging_fan", 5), ("room_window_panorama", 8),
                        ("room_hanging_knot", 11), ("room_window_lake", 13)] {
            tea.objects.append(piece(id, x, 1))
        }
        for (key, x, y) in [
            ("i_fireplace", 1, 3), ("i_tea_cabinet", 4, 3), ("i_bonsai", 6, 3),
            ("i_bookcase", 10, 3), ("i_counter_double", 12, 3), ("i_counter_prep", 14, 3),
            ("i_floor_lamp", 0, 6), ("i_rug_red", 3, 8), ("i_sofa_jade", 3, 6),
            ("i_armchair_jade", 1, 7), ("i_coffee_table", 3, 7), ("i_screen", 6, 6),
            ("i_rug_jade", 12, 8), ("i_chair_front", 12, 5), ("i_chair_left", 14, 6),
            ("i_chair_right", 10, 6), ("i_chair_back", 12, 7), ("i_floor_lamp", 15, 8),
            ("i_plum_vase", 6, 9), ("n_pot_bamboo", 10, 9), ("i_rush_mat", 8, 10)
        ] { tea.objects.append(piece(key, x, y)) }
        tea.objects.append(piece("i_dumpling_table", 12, 6, "饺子 · Dumplings"))
        tea.objects.append(piece("i_tea_set", 3, 7, "茶 · Tea", dy: -12, depth: 13))
        for x in stride(from: 0, to: 20, by: 2) {
            grove.objects.append(piece("n_bamboo_grove", x, x % 3 + 3))
            grove.objects.append(piece("n_bamboo", x, 14 - x % 3))
        }
        grove.objects += [piece("s_campfire", 8, 7), piece("n_log", 8, 8), piece("n_rock_stack", 13, 6)]
        var result = JadeWorld(name: "Willow Creek", map: village)
        result.maps += [tea, grove]
        result.characters = [teaMerchant(in: result)]
        var parts = teaHouse
        for i in parts.indices {
            parts[i].point.x -= 14 * 24 + 12
            parts[i].point.y -= 9 * 24
        }
        result.prefabs = [JadePrefab(name: "Jade tea house", objects: parts)]
        return result
    }

    static func teaMerchant(in world: JadeWorld) -> JadeCharacter {
        var mei = JadeCharacter(name: "林梅 · Lin Mei", age: 31, occupation: "Tea house keeper",
                                personality: "Warm, practical and fond of sharing recipes from her family garden.",
                                appearance: .teaMerchant,
                                voiceID: "sWFjfLoPg7p07sMt2Cfl", speed: 0.92) // Jade · Warm, Natural (Mandarin)
        mei.greetings = [
            JadeLine("你好！要不要喝杯茶？", "Nǐ hǎo! Yào bu yào hē bēi chá?", "Hello! Would you like a cup of tea?"),
            JadeLine("来啦！今天的菜很新鲜。", "Lái la! Jīntiān de cài hěn xīnxiān.", "You’re here! Today’s vegetables are very fresh.")
        ]
        let tea = JadeExchange(
            question: JadeLine("今天有什么茶？", "Jīntiān yǒu shénme chá?", "What tea do you have today?"),
            answer: JadeLine("有茉莉花茶，也有龙井茶。", "Yǒu mòlìhuā chá, yě yǒu Lóngjǐng chá.", "We have jasmine tea and Longjing tea."))
        let garden = JadeExchange(
            question: JadeLine("这些菜是你种的吗？", "Zhèxiē cài shì nǐ zhòng de ma?", "Did you grow these vegetables?"),
            answer: JadeLine("是啊，我家有个小菜园。", "Shì a, wǒ jiā yǒu ge xiǎo càiyuán.", "Yes, we have a small vegetable garden at home."))
        mei.dialogue = [
            tea, JadeExchange(
                question: JadeLine("你喜欢喝哪种茶？", "Nǐ xǐhuan hē nǎ zhǒng chá?", "What kind of tea do you like?"),
                answer: JadeLine("我最喜欢茉莉花茶，闻起来很香。", "Wǒ zuì xǐhuan mòlìhuā chá, wén qǐlai hěn xiāng.",
                                 "Jasmine tea is my favorite. It smells wonderful."), parentID: tea.id),
            garden, JadeExchange(
                question: JadeLine("我想种胡萝卜。", "Wǒ xiǎng zhòng húluóbo.", "I’d like to grow carrots."),
                answer: JadeLine("我这儿有种子。记得每天浇水！", "Wǒ zhèr yǒu zhǒngzi. Jìde měitiān jiāoshuǐ!",
                                 "I have seeds here. Remember to water them every day!"), parentID: garden.id),
            JadeExchange(
                question: JadeLine("你收什么菜？", "Nǐ shōu shénme cài?", "What vegetables do you buy?"),
                answer: JadeLine("韭菜、白菜、胡萝卜和土豆我都收。", "Jiǔcài, báicài, húluóbo hé tǔdòu wǒ dōu shōu.",
                                 "I buy leeks, cabbage, carrots and potatoes."))
        ]
        mei.shopEnabled = true
        if let tea = world.maps.first(where: {
            $0.name.localizedCaseInsensitiveContains("tea house") || $0.name.contains("茶楼") || $0.name.contains("茶馆")
        }) {
            let times = JadeTime.allCases.filter { $0 != .night }
            let preferred = JadeCell(8, 5)
            let floor = tea.tiles.indices.map { JadeCell($0 % tea.columns, $0 / tea.columns) }
            let sorted = floor.sorted { a, b in
                abs(a.x-preferred.x) + abs(a.y-preferred.y) < abs(b.x-preferred.x) + abs(b.y-preferred.y)
            }
            if let cell = sorted.first(where: { cell in
                times.allSatisfy { world.placementIssue(cell, in: tea, at: $0, excluding: mei.id) == nil }
            }) {
                for time in times { mei.setShift(time, map: tea, cell: cell) }
            }
        }
        return mei
    }
}
