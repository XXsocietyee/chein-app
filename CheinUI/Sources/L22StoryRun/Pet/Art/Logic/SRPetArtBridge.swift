import Foundation

/// 宠物模式现在那份台面（SRPetModeItem、SRPetPlayRig）换成这里的一样东西，接的时候一行就够。
extension SRPetArtItem {
    /// 没有图的（吊牌、大字、骰子、垫子、影子、灰、相片、表盘）返回 nil，照旧自己画。
    /// falls：天上掉的、投出去的、滚着的球，地上要有影子；举在头顶、叼在嘴里、插在头后面的没有。
    init?(_ item: SRPetModeItem, rig: SRPetPlayRig? = nil, look: DGLook, falls: Bool = false) {
        let code: String
        var mark = 0, up = 0.0, isThing = false
        switch item.art {
        case .thing(let thing): code = SRPetArtSource.thing(thing.rawValue); isThing = true
        case .part(let part): code = SRPetArtSource.item(part.rawValue)
        case .paper(let paper, let n): code = SRPetArtSource.item(paper.rawValue); mark = n
        case .drop: code = SRPetArtSource.drop
        case .ball: code = SRPetArtSource.ball(look); up = SRPetModeBall.radius * item.scale   // 那边从底边量，这边从正中量
        case .cookie: code = SRPetArtSource.cookie
        default: return nil
        }
        guard SRPetArtTable.has(code) else { return nil }
        self.init(code, at: item.spot, height: item.height + up, scale: item.scale, angle: item.angle, spin: isThing ? 0 : item.spin, alpha: item.alpha, mark: mark, floats: isThing)
        if let thing = SRPetArtTable.thing(code) {
            shadow = .standing(thing, scale: item.scale)
            if let rig { take(rig) }
        } else if falls, case .ball = item.art { shadow = .ball(height: height) } else if falls, item.height > 0.3 { shadow = .falling(height: item.height) }
    }

    /// 摇了多少、门开几成、钟摆荡到哪，都从正在玩的那一份来。
    mutating func take(_ rig: SRPetPlayRig) {
        play.turned = rig.turned; play.speed = rig.speed; play.isDown = rig.isDown; play.minute = rig.minute; play.hour = rig.hour; play.open = rig.door; play.lift = rig.lifted
        motion.isDown = rig.isDown; motion.swing = rig.swing; motion.press = rig.press; motion.knock = rig.knock; motion.open = rig.door
        // 那边眼睛没亮是 0.15，亮足了 1.2。
        motion.eyes = min(1, max(0, (rig.eyes - 0.15) / 1.05)); motion.beam = rig.beam
        bump = rig.hop
        if rig.talking > 0 { play.isTalking = true; angle -= sin(rig.time / 0.09) * 0.045; height += abs(sin(rig.time / 0.13)) * 0.22 * scale }
    }
}
