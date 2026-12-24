import Foundation

/// 宠物在这一刻换成什么样子。frame 有值就停在那一帧，没有就接着动。towardDie：脸朝自己那颗骰子。
struct SRWinPetCue: Equatable, Sendable {
    var at: Double, clip: DGPetClip, frame: Int?, towardDie = false
    /// 压扁（负）拔高（正）、歪向自己那颗（正）、跳多高、自己那颗跟着蹦多高。
    var squash = 0.0, lean = 0.0, hop = 0.0, dieHop = 0.0
    /// 从这一刻起一直垂着多少、是不是憋着抖、是不是朝玩家走过来。
    var sag = 0.0, shivers = false, walksOver = false
    /// 只动一下身子，手上做着的不换。
    var isBeat = false
    /// 网页在这一刻震哪一下。
    var buzz: SRFeelBuzz?

    /// 光从骰子走到宠物要多久。distance 是两者在地上隔多远。
    static func travel(_ distance: Double) -> Double { 0.62 * pow(max(0, distance) / 150, 0.4545) }

    static func make(plan: SRWinPlan, kind: DGRollKind, distance: Double, full: Bool = false) -> [SRWinPetCue] {
        let passed = plan.tier.passed, end = plan.duration
        if plan.reduced { return [SRWinPetCue(at: 0, clip: last(plan, kind: kind), frame: 0)] }
        var cues: [SRWinPetCue] = []
        func add(_ at: Double, _ clip: DGPetClip, _ frame: Int? = nil, _ change: (inout SRWinPetCue) -> Void = { _ in }) {
            var cue = SRWinPetCue(at: at, clip: clip, frame: frame); change(&cue); cues.append(cue)
        }
        if plan.tier == .lucky {   // 手举到一半，看着自己的光被抽走
            add(min(0.06, plan.touch / 2), .cheer) { $0.squash = -2 }
            add(plan.touch + plan.lose, .cheer, 7) { $0.squash = 1.2 }
        } else { add(0, .idle, 10) { $0.squash = -0.8 } }

        if passed {   // 愣住 → 看自己的骰子 → 不服 → 垂下去 → 偷看你一眼
            let start = plan.release + plan.stop + min(travel(distance), plan.tail * 0.35), room = end - start
            let brief = room < 1.5, z = brief ? min(0.85, room / 1.35) : min(1, room / 2.45), loud = SRWinLight.loudness(plan, kind: kind, full: full)
            add(start, .idle, 0) { $0.squash = -5 - 2 * loud; $0.lean = -1.3; $0.dieHop = 6 + 3 * loud; $0.buzz = .startle }
            add(start + min(0.13, room * 0.12), .idle, 10) { $0.squash = 3 }
            add(start + 0.56 * z, .sniff, 5) { $0.towardDie = true; $0.lean = 0.7 }
            if !brief {
                add(start + 0.9 * z, .sniff, 10) { $0.towardDie = true; $0.squash = -2.4; $0.lean = 1; $0.dieHop = 3 }
                add(start + 1.13 * z, .poke, 4) { $0.towardDie = true; $0.squash = -4.5; $0.dieHop = 6; $0.buzz = .petPoke }
                add(start + 1.24 * z, .poke, 4) { $0.towardDie = true; $0.squash = 3.4 }
            }
            add(start + (brief ? 1 : 1.5) * z, .sad) { $0.squash = 2.6; $0.sag = -0.075 }
            if !brief {
                add(start + 2.08 * z, .idle, 21) { $0.squash = 1.4; $0.sag = -0.05 }
                add(start + 2.44 * z, .sad) { $0.squash = -1.8; $0.sag = -0.09 }
            }
        } else if talks(plan, kind: kind) {   // 张着手把那句说完，身子跟着一顿一顿
            add(SRWinWord.talk, .talk) { $0.squash = 2.4; $0.hop = 0.6; $0.dieHop = 5 }
            var at = SRWinWord.talk * 2, side = 0.5
            while at < end - 0.2 { add(at, .talk) { $0.isBeat = true; $0.squash = -1.6; $0.lean = side }; at += 0.42; side = -side }
        } else {   // 装没事。还能重掷时只演到这儿；结尾接着憋不住，走过来
            let start = plan.release, room = end - start
            add(start + min(0.06, room * 0.05), .idle, 24) { $0.squash = 1.6 }
            if plan.keepsGlow {
                let z = min(1, room / 1.1)
                add(start + 0.52 * z, .sniff, 10) { $0.towardDie = true }
                add(start + 0.9 * z, .idle, 21) { $0.squash = 1 }
            } else {   // 收住，走过来，把它那点光分你
                let z = min(1, room / 2.05)
                add(start + 0.33 * z, .sniff, 18) { $0.shivers = true }
                add(start + 0.64 * z, .cheer) { $0.squash = -4; $0.hop = 1.4; $0.dieHop = 8 }
                add(start + 1.13 * z, .idle, 7) { $0.squash = -1.4 }
                add(start + 1.29 * z, .walkf) { $0.walksOver = true }
                add(start + 1.72 * z, .sniff, 5) { $0.towardDie = true; $0.squash = -1.6; $0.buzz = .giveWarm }
            }
        }
        return cues
    }

    /// 输了马上接一句：结尾不说，还能再掷也先不说。
    static func talks(_ plan: SRWinPlan, kind: DGRollKind) -> Bool { !plan.tier.passed && !plan.keepsGlow && kind != .end }
    /// 减弱动态、点了赶路，直接停在这个动作上。
    static func last(_ plan: SRWinPlan, kind: DGRollKind) -> DGPetClip { plan.tier.passed ? .sad : talks(plan, kind: kind) ? .talk : .cheer }

    /// 不许站到自己那颗前面：比它离镜头近了，就退到它后面一点。
    static func clear(pet: DGGround, die: DGGround) -> DGGround { DGGround(distance: max(pet.distance, die.distance + 0.4), x: pet.x) }
}
