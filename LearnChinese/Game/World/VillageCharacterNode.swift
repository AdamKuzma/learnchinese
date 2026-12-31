//
//  VillageCharacterNode.swift
//  LearnChinese
//
//  A person in the world: the player with a walk cycle, or a villager who stands and breathes.
//

import SpriteKit

enum VillageFacing: String {
    case down, up, left, right
}

enum VillageTextures {
    private static var cache: [String: SKTexture] = [:]

    /// Pixel art must stay crisp, so every texture is sampled without smoothing.
    static func texture(_ name: String) -> SKTexture {
        if let texture = cache[name] { return texture }
        let texture = SKTexture(imageNamed: name)
        texture.filteringMode = .nearest
        cache[name] = texture
        return texture
    }
}

final class VillageCharacterNode: SKNode {
    /// Character art is drawn at twice the pixel density of the scenes.
    static let artDensity: CGFloat = 2

    private let sprite = SKSpriteNode()
    private let shadow = SKShapeNode(ellipseOf: CGSize(width: 22, height: 8))
    private var cycles: [VillageFacing: [SKTexture]] = [:]
    private var pose: (facing: VillageFacing, walking: Bool)?
    private let unit: CGFloat

    /// Height of the character in map pixels, for placing markers above the head.
    private(set) var tallness: CGFloat = 0

    private init(scale: CGFloat) {
        unit = scale / Self.artDensity
        super.init()

        shadow.fillColor = SKColor(white: 0, alpha: 0.28)
        shadow.strokeColor = .clear
        shadow.setScale(scale)
        shadow.position = CGPoint(x: 0, y: 1)
        shadow.zPosition = -0.5
        addChild(shadow)

        sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
        addChild(sprite)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static func player(scale: CGFloat) -> VillageCharacterNode {
        let node = VillageCharacterNode(scale: scale)
        func frames(_ name: String) -> [SKTexture] {
            (0..<4).map { VillageTextures.texture("vg_player_\(name)_\($0)") }
        }
        node.cycles = [.down: frames("down"), .up: frames("up"), .left: frames("side"), .right: frames("side")]
        node.show(facing: .down, walking: false)
        return node
    }

    static func villager(_ id: String, scale: CGFloat) -> VillageCharacterNode {
        let node = VillageCharacterNode(scale: scale)
        let frames = [VillageTextures.texture("vg_npc_\(id)_0"), VillageTextures.texture("vg_npc_\(id)_1")]
        node.fit(frames[0])
        let breathe = SKAction.animate(with: frames, timePerFrame: 0.62, resize: false, restore: false)
        node.sprite.run(.sequence([.wait(forDuration: .random(in: 0...0.6)), .repeatForever(breathe)]))
        return node
    }

    private func fit(_ texture: SKTexture) {
        sprite.texture = texture
        sprite.size = CGSize(width: texture.size().width * unit, height: texture.size().height * unit)
        tallness = sprite.size.height
    }

    /// Switches the player's animation; does nothing when the pose has not changed.
    func show(facing: VillageFacing, walking: Bool) {
        if let pose, pose.facing == facing, pose.walking == walking { return }
        pose = (facing, walking)
        guard let frames = cycles[facing], frames.count == 4 else { return }

        sprite.removeAction(forKey: "walk")
        fit(frames[1])
        // The side view is drawn facing left.
        sprite.xScale = facing == .right ? -1 : 1
        if walking {
            let cycle = SKAction.animate(with: frames, timePerFrame: 0.12, resize: false, restore: false)
            sprite.run(.repeatForever(cycle), withKey: "walk")
        }
    }
}
