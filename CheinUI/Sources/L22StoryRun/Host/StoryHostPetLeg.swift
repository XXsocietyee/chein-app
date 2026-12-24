import SRCore

/// 服务器说的这一站，换成宠物那一面认得的样子。不碰界面，Checks/dice 的 PetLeg 测试从这里走到开玩。
enum StoryHostPetLeg {
    /// 没配过、这一站没有、写错了名字：都只是陪着走，没有游戏。
    static func stop(_ run: RunState, left: Int?, total: Int?) -> SRPetModeStop {
        let leg = run.leg.leg.flatMap { $0.stop == run.road.now ? $0 : nil }, talk = leg.flatMap(talk)
        var stop = SRPetModeStop(number: run.road.now,
                                 leg: SRPetModeLeg(hasGame: leg?.play != nil && (leg?.play != SRPetModeGame.ask.rawValue || talk != nil), object: leg?.thing ?? leg?.word, part: leg?.part, game: leg?.play, metersLeft: left, metersTotal: total),
                                 carry: leg?.paper.flatMap(SRPetModePaper.init(rawValue:)) ?? .letter, count: leg?.count, item: leg?.item, cover: leg?.cover.flatMap(SRPetModeThing.init(rawValue:)), need: leg?.dc,
                                 isQuiet: run.road.over || run.place.quiet.contains(run.road.now))
        stop.talk = talk
        return stop
    }
    /// 「问」的句子。编号就是第几句，问了哪一句照这个告诉服务器。
    private static func talk(_ leg: RunLeg) -> SRPetPlayPerson? {
        guard let ask = leg.ask, !ask.items.isEmpty else { return nil }
        return SRPetPlayPerson(name: leg.thing.flatMap(SRPetModeThing.init(rawValue:))?.name ?? leg.word ?? "", way: .ask, open: ask.open, more: ask.more, facts: ask.items.enumerated().map { i, item in
            SRPetPlayFact(id: "\(i)", ask: item.q, say: item.say, back: (item.back ?? []).map { SRPetPlayReply(text: $0.t, say: $0.say, flag: "") })
        })
    }
}
