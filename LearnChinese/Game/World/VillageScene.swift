//
//  VillageScene.swift
//  LearnChinese
//
//  The world the player walks around in: one map at a time, drawn with SpriteKit.
//  The scene moves the player, keeps the camera on them and tells the game what they are standing next to.
//

import GameController
import SpriteKit

final class VillageScene: SKScene {
    weak var game: VillageGame?
    /// Quest markers that follow a person or a thing, with where they would sit if nothing covered them.
    private var pinned: [(node: SKNode, target: String, x: Double, y: Double)] = []
    /// The top edge of the view, in map pixels.
    private var viewTop = 0.0
    /// How much of the top of the view, in points, is covered by the quest strip.
    var topInset: CGFloat = 0 {
        didSet {
            guard topInset != oldValue else { return }
            updateCamera()
            refresh()
        }
    }

    private let world = SKNode()
    private let cameraNode = SKCameraNode()
    private let curtain = SKSpriteNode(color: SKColor(red: 0.07, green: 0.05, blue: 0.04, alpha: 1), size: CGSize(width: 10, height: 10))
    private let background = SKSpriteNode()
    private let markers = SKNode()
    private let prompt = VillageMarkers.prompt()

    private var map: VillageMap?
    private var isHome = false
    private var player: VillageCharacterNode?
    private var people: [(person: VillageMap.Person, node: VillageCharacterNode)] = []
    private var props: [String: SKSpriteNode] = [:]
    private var spots: [VillageMap.Spot] = []
    private var blockers: [VillageRect] = []
    private var exitSigns: [String: VillageExitSign] = [:]

    var mapID: String? { map?.id }
    private(set) var playerX = 0.0
    private(set) var playerY = 0.0
    private(set) var facing = VillageFacing.down
    private var zoneID: String?
    private var lastUpdate: TimeInterval = 0
    private var isTransitioning = false

    private static let walkSpeed = 78.0

    // MARK: - Setup

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = SKColor(red: 0.07, green: 0.05, blue: 0.04, alpha: 1)

        addChild(world)
        background.anchorPoint = .zero
        background.zPosition = 0
        world.addChild(background)
        markers.zPosition = 6000
        world.addChild(markers)
        prompt.zPosition = 6500
        prompt.isHidden = true
        world.addChild(prompt)

        addChild(cameraNode)
        camera = cameraNode
        curtain.zPosition = 10_000
        curtain.alpha = 0
        cameraNode.addChild(curtain)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didChangeSize(_ oldSize: CGSize) {
        updateCamera()
        refresh()
    }

    /// Points on screen per map pixel. The street fills the view in both directions; interiors are drawn so
    /// people stay the same size on screen.
    private var zoom: Double {
        guard let map, size.width > 0, size.height > 0 else { return 1 }
        return min(3.4, max(1.15, max(size.width / 640, size.height / 360))) / map.characterScale
    }

    /// The gap above a map that is shorter than the view: centred, or lower if that clears the quest strip.
    private var gapAbove: Double {
        guard let map else { return 0 }
        let slack = max(0, size.height / zoom - map.height)
        return min(slack, max(slack / 2, topInset / zoom))
    }

    /// Markers stay below this line, so the quest strip never hides one that sits on the back wall.
    private var markerCeiling: Double {
        guard let map else { return 0 }
        return viewTop + topInset / zoom + 16 * map.characterScale
    }

    /// Slides quest markers out from under the quest strip, and hides the one the prompt is standing in for.
    private func placePinnedMarkers(promptOn target: String? = nil) {
        guard let map else { return }
        let ceiling = markerCeiling
        for pin in pinned {
            // Only a marker that is nearly in view is moved; one far above the screen stays with its owner.
            let isJustCovered = pin.y < ceiling && ceiling - pin.y < 140 * map.characterScale
            pin.node.position = point(pin.x, isJustCovered ? ceiling : pin.y)
            pin.node.isHidden = pin.target == target
        }
    }

    private func point(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: x, y: (map?.height ?? 0) - y)
    }

    /// Things further down the screen are drawn in front of things further up.
    private func depth(_ y: Double) -> CGFloat {
        10 + y
    }

    // MARK: - Loading a map

    func enter(mapID: String, x: Double, y: Double, facing: VillageFacing) {
        guard let map = VillageMaps.map(mapID) else { return }
        self.map = map
        playerX = x
        playerY = y
        self.facing = facing
        // Left unset so the room the player arrives in is announced like any other.
        zoneID = nil

        for child in world.children where child !== background && child !== markers && child !== prompt {
            child.removeFromParent()
        }
        people = []
        props = [:]
        exitSigns = [:]
        prompt.isHidden = true

        background.size = CGSize(width: map.width, height: map.height)

        for (index, occluder) in map.occluders.enumerated() {
            let node = SKSpriteNode(texture: VillageTextures.texture("vg_occ_\(map.id)_\(index)"))
            node.anchorPoint = CGPoint(x: 0, y: 1)
            node.size = CGSize(width: occluder.rect.width, height: occluder.rect.height)
            node.position = point(occluder.rect.x, occluder.rect.y)
            node.zPosition = depth(occluder.baseY)
            world.addChild(node)
        }

        for exit in map.exits {
            let sign = VillageExitSign(text: exit.label, scale: map.characterScale)
            sign.position = point(exit.labelAt[0], exit.labelAt[1])
            sign.zPosition = 5500
            world.addChild(sign)
            exitSigns[exit.to] = sign
        }

        let player = VillageCharacterNode.player(scale: map.characterScale)
        world.addChild(player)
        self.player = player

        refresh()
        placePlayer(walking: false)
        updateCamera()
    }

    /// Brings the world in line with the story: who is here, what the apartment looks like, where the quest points.
    func refresh() {
        guard let map, let game else { return }
        let state = game.session.state

        isHome = VillageStory.showsHomeLayout(map: map.id, in: state)
        background.texture = VillageTextures.texture(map.image(home: isHome))
        blockers = map.blockers(home: isHome)

        // People
        let present = map.npcs.filter { VillageStory.isPresent(slot: $0.slot, in: state) }
        let presentSlots = Set(present.map(\.slot))
        for entry in people where !presentSlots.contains(entry.person.slot) {
            entry.node.removeFromParent()
        }
        people.removeAll { !presentSlots.contains($0.person.slot) }
        for person in present where !people.contains(where: { $0.person.slot == person.slot }) {
            let node = VillageCharacterNode.villager(person.npc, scale: map.characterScale)
            node.position = point(person.x, person.y)
            node.zPosition = depth(person.y)
            world.addChild(node)
            people.append((person, node))
        }
        blockers += people.map { map.footprint(of: $0.person) }

        // Things to look at, and props standing on the floor
        spots = map.spots(home: isHome).filter { VillageStory.isSpotPresent(map: map.id, spot: $0.id, in: state) }
        let spotIDs = Set(spots.map(\.id))
        for (id, node) in props where !spotIDs.contains(id) {
            node.run(.sequence([.fadeOut(withDuration: 0.25), .removeFromParent()]))
            props[id] = nil
        }
        for spot in spots {
            guard let sprite = spot.sprite, let at = spot.at, let width = spot.width else { continue }
            if props[spot.id] == nil {
                let texture = VillageTextures.texture(sprite)
                let node = SKSpriteNode(texture: texture)
                node.anchorPoint = CGPoint(x: 0.5, y: 0)
                node.size = CGSize(width: width, height: width * texture.size().height / texture.size().width)
                node.position = point(at[0], at[1])
                node.zPosition = depth(at[1])
                world.addChild(node)
                props[spot.id] = node
            }
            if let footprint = spot.footprint {
                blockers.append(footprint)
            }
        }

        refreshMarkers(state)
    }

    // MARK: - Quest markers

    private func refreshMarkers(_ state: VillageState) {
        guard let map else { return }
        markers.removeAllChildren()
        for sign in exitSigns.values {
            sign.isHighlighted = false
        }

        pinned = []

        func add(_ node: SKNode, x: Double, y: Double, pin target: String? = nil) {
            // The marker bobs inside a holder, so the holder can be moved without disturbing it.
            let holder = SKNode()
            holder.position = point(x, y)
            holder.setScale(map.characterScale)
            holder.addChild(node)
            markers.addChild(holder)
            if let target {
                pinned.append((holder, target, x, y))
            }
        }

        for target in VillageStory.targets(in: state) {
            guard target.mapID == map.id else {
                // The way out that leads there: straight to it from the street, otherwise back to the street.
                let sign = exitSigns[target.mapID] ?? exitSigns["village"]
                sign?.isHighlighted = true
                continue
            }

            switch target {
            case .npc(let slot):
                if let entry = people.first(where: { $0.person.slot == slot }) {
                    add(VillageMarkers.quest(), x: entry.person.x, y: entry.person.y - Double(entry.node.tallness) - 7 * map.characterScale, pin: slot)
                }
            case .spot(_, let id):
                if let spot = spots.first(where: { $0.id == id }) {
                    add(VillageMarkers.quest(), x: spot.bounds.midX, y: spot.bounds.y - 7 * map.characterScale, pin: id)
                }
            case .anySpot:
                for spot in spots where spot.word != nil && !state.inspected.contains("\(map.id).\(spot.id)") {
                    add(VillageMarkers.hint(), x: spot.bounds.midX, y: spot.bounds.y + min(10, spot.bounds.height / 3))
                }
            case .zone(_, let id):
                if let zone = map.zones.first(where: { $0.id == id }), let floor = walkableCentre(of: zone, in: map) {
                    let ring = VillageMarkers.floor()
                    ring.position = point(floor.x, floor.y)
                    ring.setScale(map.characterScale)
                    ring.zPosition = -5990
                    markers.addChild(ring)
                    add(VillageMarkers.arrow(), x: floor.x, y: floor.y - 26 * map.characterScale)
                }
            }
        }
        placePinnedMarkers()
    }

    /// The middle of the biggest patch of floor inside a room.
    private func walkableCentre(of zone: VillageMap.Zone, in map: VillageMap) -> (x: Double, y: Double)? {
        var best: VillageRect?
        for room in zone.rects {
            for floor in map.walk {
                let x = max(room.x, floor.x)
                let y = max(room.y, floor.y)
                let overlap = VillageRect(x: x, y: y, width: min(room.maxX, floor.maxX) - x, height: min(room.maxY, floor.maxY) - y)
                if overlap.width > 0, overlap.height > 0, overlap.area > (best?.area ?? 0) {
                    best = overlap
                }
            }
        }
        return best.map { ($0.midX, $0.midY) }
    }

    // MARK: - Frame loop

    override func update(_ currentTime: TimeInterval) {
        let delta = lastUpdate == 0 ? 0 : min(currentTime - lastUpdate, 1.0 / 20)
        lastUpdate = currentTime
        guard let map, let game else { return }

        let isFrozen = game.session.isBusy || isTransitioning || game.isPaused
        var push = isFrozen ? CGVector.zero : game.input
        if !isFrozen, push == .zero {
            push = keyboardPush()
        }

        let strength = Double(hypot(push.dx, push.dy))
        let isWalking = strength > 0.12
        if isWalking {
            let distance = Self.walkSpeed * map.characterScale * min(1, strength) * delta
            let stepX = Double(push.dx) / strength * distance
            let stepY = Double(push.dy) / strength * distance
            // Standing somewhere that just became blocked (someone arrived, furniture was delivered): let the player walk out.
            let obstacles = map.canStand(at: playerX, playerY, blockers: blockers) ? blockers : []

            if map.canStand(at: playerX + stepX, playerY, blockers: obstacles) {
                playerX += stepX
            }
            if map.canStand(at: playerX, playerY + stepY, blockers: obstacles) {
                playerY += stepY
            }
            if abs(push.dx) > abs(push.dy) {
                facing = push.dx < 0 ? .left : .right
            } else {
                facing = push.dy < 0 ? .up : .down
            }
        }

        placePlayer(walking: isWalking)
        updateCamera()
        guard !isFrozen else {
            prompt.isHidden = true
            placePinnedMarkers()
            return
        }

        if let exit = map.exit(at: playerX, playerY) {
            leave(through: exit)
            return
        }

        let zone = map.zone(at: playerX, playerY)
        if zone?.id != zoneID {
            zoneID = zone?.id
            if let zone {
                game.entered(zone: zone, in: map)
            }
        }

        updateNearby(map)
    }

    private func keyboardPush() -> CGVector {
        guard let keys = GCKeyboard.coalesced?.keyboardInput else { return .zero }
        func isDown(_ codes: GCKeyCode...) -> Bool {
            codes.contains { keys.button(forKeyCode: $0)?.isPressed == true }
        }
        var push = CGVector.zero
        if isDown(.leftArrow, .keyA) { push.dx -= 1 }
        if isDown(.rightArrow, .keyD) { push.dx += 1 }
        if isDown(.upArrow, .keyW) { push.dy -= 1 }
        if isDown(.downArrow, .keyS) { push.dy += 1 }
        return push
    }

    private func placePlayer(walking: Bool) {
        guard let player else { return }
        player.position = point(playerX, playerY)
        player.zPosition = depth(playerY)
        player.show(facing: facing, walking: walking)
    }

    private func updateCamera() {
        guard let map, size.width > 0, size.height > 0 else { return }
        let zoom = zoom
        cameraNode.setScale(1 / zoom)
        curtain.size = CGSize(width: size.width + 40, height: size.height + 40)

        let halfWidth = size.width / zoom / 2
        let halfHeight = size.height / zoom / 2
        let lookAtY = playerY - 18 * map.characterScale
        let x = map.width <= halfWidth * 2 ? map.width / 2 : min(max(playerX, halfWidth), map.width - halfWidth)
        var y = min(max(lookAtY, halfHeight), map.height - halfHeight)
        if map.height <= halfHeight * 2 {
            y = halfHeight - gapAbove
        }
        cameraNode.position = point(x, y)
        viewTop = y - halfHeight
    }

    // MARK: - Reaching things

    private func updateNearby(_ map: VillageMap) {
        var nearby: VillageGame.Nearby?
        var anchor: (x: Double, y: Double)?
        var target: String?

        let reachable = people
            .filter { map.canTalk(to: $0.person, from: playerX, playerY) }
            .min { hypot($0.person.x - playerX, $0.person.y - playerY) < hypot($1.person.x - playerX, $1.person.y - playerY) }

        if let reachable {
            nearby = .talk(slot: reachable.person.slot)
            target = reachable.person.slot
            anchor = (reachable.person.x, reachable.person.y - Double(reachable.node.tallness) - 6 * map.characterScale)
        } else {
            // When several things are in reach, the nearest wins; a chair beats the table it is tucked under.
            let spot = spots
                .filter { map.canReach($0, from: playerX, playerY) }
                .min { first, second in
                    let a = first.bounds.distance(to: playerX, playerY)
                    let b = second.bounds.distance(to: playerX, playerY)
                    return a == b ? first.bounds.area < second.bounds.area : a < b
                }
            if let spot {
                nearby = .look(spot: spot.id, word: spot.word)
                target = spot.id
                anchor = (spot.bounds.midX, spot.bounds.y - 6 * map.characterScale)
            }
        }

        if let anchor, let nearby {
            prompt.isHidden = false
            prompt.position = point(anchor.x, max(anchor.y, markerCeiling))
            prompt.setScale(map.characterScale)
            VillageMarkers.setPrompt(prompt, isTalk: nearby.isTalk)
        } else {
            prompt.isHidden = true
        }
        placePinnedMarkers(promptOn: target)
        game?.setNearby(nearby)
    }

    /// Turns the player to face whoever they are about to talk to, or whatever they are about to look at.
    func turnPlayer(towards nearby: VillageGame.Nearby) {
        var target: (x: Double, y: Double)?
        switch nearby {
        case .talk(let slot):
            target = people.first { $0.person.slot == slot }.map { ($0.person.x, $0.person.y) }
        case .look(let id, _):
            target = spots.first { $0.id == id }.map { ($0.bounds.midX, $0.bounds.midY) }
        }
        guard let target else { return }
        let dx = target.x - playerX
        let dy = target.y - playerY
        if abs(dx) > abs(dy) {
            facing = dx < 0 ? .left : .right
        } else {
            facing = dy < 0 ? .up : .down
        }
        placePlayer(walking: false)
    }

    // MARK: - Doors

    private func leave(through exit: VillageMap.Exit) {
        guard let map, let game else { return }
        guard let destination = VillageMaps.map(exit.to), let spawn = destination.spawns[exit.spawn] else { return }

        guard game.canPass(to: exit.to) else {
            // Step back from a door that stays shut, to where coming out of it would put the player.
            if let back = destination.exits.first(where: { $0.to == map.id })?.spawn, let outside = map.spawns[back] {
                playerX = outside.x
                playerY = outside.y
                facing = .down
                placePlayer(walking: false)
            }
            return
        }

        isTransitioning = true
        game.setNearby(nil)
        prompt.isHidden = true
        curtain.run(.sequence([
            .fadeIn(withDuration: 0.2),
            .run { [weak self] in
                self?.enter(mapID: exit.to, x: spawn.x, y: spawn.y, facing: VillageFacing(rawValue: spawn.facing) ?? .down)
                self?.game?.arrived(in: destination)
            },
            .wait(forDuration: 0.08),
            .fadeOut(withDuration: 0.24),
            .run { [weak self] in self?.isTransitioning = false }
        ]))
    }
}
