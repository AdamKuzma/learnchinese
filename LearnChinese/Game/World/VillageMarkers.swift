//
//  VillageMarkers.swift
//  LearnChinese
//
//  The small things drawn over the world: quest markers, the "you can talk / look here" bubble and door signs.
//

import SpriteKit

enum VillageMarkers {
    static let gold = SKColor(red: 0.98, green: 0.78, blue: 0.27, alpha: 1)
    static let ink = SKColor(red: 0.17, green: 0.10, blue: 0.07, alpha: 1)
    static let paper = SKColor(red: 0.97, green: 0.91, blue: 0.78, alpha: 1)

    /// Text is drawn large and scaled down so it stays sharp when the camera zooms in.
    static func label(_ text: String, size: CGFloat, color: SKColor) -> SKLabelNode {
        let label = SKLabelNode(fontNamed: "PingFangSC-Semibold")
        label.text = text
        label.fontSize = size * 4
        label.fontColor = color
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.setScale(0.25)
        return label
    }

    private static func bobbing(_ node: SKNode, by distance: CGFloat = 3) -> SKNode {
        let up = SKAction.moveBy(x: 0, y: distance, duration: 0.42)
        up.timingMode = .easeInEaseOut
        node.run(.repeatForever(.sequence([up, up.reversed()])))
        let holder = SKNode()
        holder.addChild(node)
        return holder
    }

    private static func triangle(width: CGFloat, height: CGFloat) -> SKShapeNode {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -width / 2, y: height))
        path.addLine(to: CGPoint(x: width / 2, y: height))
        path.addLine(to: CGPoint(x: 0, y: 0))
        path.closeSubpath()
        let shape = SKShapeNode(path: path)
        shape.fillColor = gold
        shape.strokeColor = ink
        shape.lineWidth = 1
        shape.lineJoin = .round
        return shape
    }

    /// "Someone here has something for you": a gold exclamation mark that bobs above a head or an object.
    static func quest() -> SKNode {
        let body = SKNode()
        let tail = triangle(width: 6, height: 5)
        tail.position = CGPoint(x: 0, y: 0)
        body.addChild(tail)
        let bubble = SKShapeNode(circleOfRadius: 6.5)
        bubble.fillColor = gold
        bubble.strokeColor = ink
        bubble.lineWidth = 1
        bubble.position = CGPoint(x: 0, y: 10)
        body.addChild(bubble)
        let mark = label("!", size: 10, color: ink)
        mark.position = CGPoint(x: 0, y: 10)
        body.addChild(mark)
        return bobbing(body)
    }

    /// A quiet sparkle on things worth looking at.
    static func hint() -> SKNode {
        let dot = SKShapeNode(circleOfRadius: 3)
        dot.fillColor = gold
        dot.strokeColor = ink
        dot.lineWidth = 0.8
        let fade = SKAction.fadeAlpha(to: 0.35, duration: 0.6)
        fade.timingMode = .easeInEaseOut
        let show = SKAction.fadeAlpha(to: 1, duration: 0.6)
        show.timingMode = .easeInEaseOut
        dot.run(.repeatForever(.sequence([fade, show])))
        return dot
    }

    /// "Go here": an arrow pointing down at a spot on the floor.
    static func arrow() -> SKNode {
        bobbing(triangle(width: 11, height: 9), by: 4)
    }

    static func floor() -> SKNode {
        let ring = SKShapeNode(ellipseOf: CGSize(width: 30, height: 12))
        ring.fillColor = gold.withAlphaComponent(0.22)
        ring.strokeColor = gold
        ring.lineWidth = 1.5
        let grow = SKAction.scale(to: 1.15, duration: 0.7)
        grow.timingMode = .easeInEaseOut
        let shrink = SKAction.scale(to: 0.9, duration: 0.7)
        shrink.timingMode = .easeInEaseOut
        ring.run(.repeatForever(.sequence([grow, shrink])))
        let holder = SKNode()
        holder.addChild(ring)
        return holder
    }

    /// The bubble over whatever the action button would act on.
    static func prompt() -> SKNode {
        let node = SKNode()
        let tail = triangle(width: 5, height: 4)
        tail.fillColor = paper
        node.addChild(tail)
        let bubble = SKShapeNode(rectOf: CGSize(width: 17, height: 12), cornerRadius: 4)
        bubble.fillColor = paper
        bubble.strokeColor = ink
        bubble.lineWidth = 1
        bubble.position = CGPoint(x: 0, y: 9.5)
        node.addChild(bubble)
        let text = label("…", size: 9, color: ink)
        text.name = "text"
        text.position = CGPoint(x: 0, y: 9.5)
        node.addChild(text)
        return node
    }

    static func setPrompt(_ node: SKNode, isTalk: Bool) {
        guard let text = node.childNode(withName: "text") as? SKLabelNode else { return }
        let wanted = isTalk ? "…" : "?"
        if text.text != wanted {
            text.text = wanted
            text.position = CGPoint(x: 0, y: isTalk ? 11.5 : 9.5)
        }
    }
}

/// A plaque naming where a door leads. It lights up when the current quest is through that door.
final class VillageExitSign: SKNode {
    private let plaque: SKShapeNode
    private let label: SKLabelNode
    private let arrow = VillageMarkers.arrow()

    var isHighlighted = false {
        didSet {
            guard isHighlighted != oldValue else { return }
            restyle()
        }
    }

    init(text: String, scale: CGFloat) {
        label = VillageMarkers.label(text, size: 7.5, color: VillageMarkers.paper)
        let width = max(22, label.frame.width + 9)
        plaque = SKShapeNode(rectOf: CGSize(width: width, height: 13), cornerRadius: 3)
        super.init()

        plaque.lineWidth = 1
        addChild(plaque)
        addChild(label)
        arrow.position = CGPoint(x: 0, y: -19)
        arrow.isHidden = true
        addChild(arrow)
        setScale(scale)
        restyle()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func restyle() {
        plaque.fillColor = isHighlighted ? VillageMarkers.gold : VillageMarkers.ink.withAlphaComponent(0.86)
        plaque.strokeColor = isHighlighted ? VillageMarkers.ink : VillageMarkers.gold.withAlphaComponent(0.8)
        label.fontColor = isHighlighted ? VillageMarkers.ink : VillageMarkers.paper
        arrow.isHidden = !isHighlighted
    }
}
