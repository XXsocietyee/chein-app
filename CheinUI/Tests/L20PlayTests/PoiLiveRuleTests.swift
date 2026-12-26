import Testing
@testable import L20Play

/// Only the server's verdict on the option marks it wrong: a lost network, the distance or the photo never does.
@Test func onlyTheServersVerdictMarksTheOptionWrong() {
    #expect(L20PoiLiveRule.isWrongAnswer("答案不正确"))
    #expect(!L20PoiLiveRule.isWrongAnswer("离据点太远，请到店后再完成"))
    #expect(!L20PoiLiveRule.isWrongAnswer("照片校验暂不可用，请稍后重试"))
    #expect(!L20PoiLiveRule.isWrongAnswer("网络异常，请重试"))
    #expect(!L20PoiLiveRule.isWrongAnswer(""))
}

/// Back from 徽章墙 the finished place keeps its medal; everything else is read.
@Test func aFinishedPlaceIsNotReadAgain() {
    #expect(L20PoiLiveRule.keepsFinished(state: "done", loaded: 3102, wanted: 3102))
    #expect(L20PoiLiveRule.keepsFinished(state: "repeat", loaded: 3102, wanted: 3102))
    #expect(!L20PoiLiveRule.keepsFinished(state: "done", loaded: 3102, wanted: 7))
    #expect(!L20PoiLiveRule.keepsFinished(state: "quiz", loaded: 3102, wanted: 3102))
    #expect(!L20PoiLiveRule.keepsFinished(state: "repeat", loaded: nil, wanted: nil))
}
