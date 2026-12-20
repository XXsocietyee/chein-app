#if DEBUG
import XCTest
@testable import Questify

final class StudioDirectorTests: XCTestCase {
    private let person = "谁曾在售票处等人？"
    private let evidence = "核对票根的缺口。"

    func testOfflineTimeAndRainChangeRouteWithoutShorteningEvidence() {
        let short = StudioDirector.Settings(brief: true)
        let wet = StudioDirector.Settings(raining: true, brief: true)
        let a = StudioDirector.advice(short, person: person, evidence: evidence, recommending: true, cue: nil)
        let b = StudioDirector.advice(wet, person: person, evidence: evidence, recommending: true, cue: nil)
        let c = StudioDirector.advice(.init(), person: person, evidence: evidence, recommending: false, cue: nil)
        XCTAssertEqual(a.focus, .voice)
        XCTAssertTrue(a.text.contains(person))
        XCTAssertFalse(a.text.contains(evidence))
        XCTAssertEqual(b.focus, .repair)
        XCTAssertTrue(b.text.contains(evidence))
        XCTAssertFalse(b.text.contains(person))
        XCTAssertTrue(b.text.contains("下雨"))
        XCTAssertTrue(b.text.contains("十分钟"))
        XCTAssertEqual(c.focus, .repair)
        XCTAssertTrue(c.text.hasSuffix(evidence))
        XCTAssertFalse(c.text.contains("十分钟"))
        XCTAssertTrue(c.source.contains("本机规则"))
    }

    func testRoleIsAnUpperBoundEvenForAConflictingClassifierOrPriorRoute() async throws {
        let question = "机器的电源是不是出了故障"
        let suggested = await StudioDirector.choose(.init(brief: true), question: question)
        let result = try XCTUnwrap(suggested)
        XCTAssertEqual(result.branch, .repair)
        let guide = StudioDirector.advice(.init(brief: true), person: person, evidence: evidence,
                                            recommending: false, cue: result)
        XCTAssertEqual(guide.focus, .repair)
        XCTAssertTrue(guide.source.contains("意图分类"))
        XCTAssertFalse(guide.text.contains(question))
        let witness = StudioDirector.Settings(role: .witness, raining: true)
        let ignored = await StudioDirector.choose(witness, question: question)
        XCTAssertNil(ignored)
        let response = StudioDirector.advice(witness, person: person, evidence: evidence,
                                             recommending: false, cue: result, previous: .repair, confirmed: .second)
        XCTAssertEqual(response.focus, .voice)
        XCTAssertTrue(response.text.contains(person))
        XCTAssertFalse(response.text.contains(evidence))
        XCTAssertFalse(response.text.contains("第二条"))
        XCTAssertFalse(response.text.contains("物证线"))
        XCTAssertFalse(response.text.contains(question))
        XCTAssertTrue(response.source.contains("角色限定"))
        let keeper = StudioDirector.advice(.init(role: .keeper, brief: true), person: person,
                                           evidence: evidence, recommending: false, cue: nil)
        XCTAssertEqual(keeper.focus, .repair)
        XCTAssertTrue(keeper.text.contains(evidence))
        XCTAssertFalse(keeper.text.contains(person))
    }

    @MainActor func testLocalSpeechRequiresEveryGateWithoutOpeningAnyDevice() {
        for mask in 0..<32 {
            let allowed = StudioDirectorSpeech.allowed(purposes: mask & 1 != 0, local: mask & 2 != 0,
                                                      microphone: mask & 4 != 0, speech: mask & 8 != 0,
                                                      foreground: mask & 16 != 0)
            XCTAssertEqual(allowed, mask == 31)
        }
    }

    func testSignComparisonIsOnlyAConservativeTextOverlap() {
        XCTAssertTrue(StudioSignComparison.overlaps(landmark: "上海 示例展览中心", sign: "示 例 展 览 中 心"))
        XCTAssertFalse(StudioSignComparison.overlaps(landmark: "上海 示例展览中心", sign: "中心"))
        XCTAssertFalse(StudioSignComparison.overlaps(landmark: "虚构 示例展览中心", sign: "示例展览中心"))
        XCTAssertFalse(StudioSignComparison.overlaps(landmark: "上海 示例展览中心", sign: "其他展览中心"))
        XCTAssertFalse(StudioSignComparison.overlaps(landmark: "上海 1234", sign: "1234"))
        XCTAssertFalse(StudioSignComparison.overlaps(landmark: "上海 示例展览中心", sign: String(repeating: "字", count: 500)))
    }

    func testPersonalPreferenceOnlyChangesOptedInDirectedForks() {
        func focus(_ previous: RadioNarrator.Branch?, _ preference: StudioDirector.Preference,
                   fork: Bool = true, role: StudioDirector.Role = .guide) -> StudioDirector.Advice {
            StudioDirector.advice(.init(role: role, brief: true), person: person, evidence: evidence,
                                  recommending: fork, cue: nil, previous: previous, preference: preference)
        }
        XCTAssertEqual(focus(.voice, .alternate).focus, .repair)
        XCTAssertEqual(focus(.repair, .alternate).focus, .voice)
        XCTAssertEqual(focus(.repair, .continueFocus).focus, .repair)
        XCTAssertTrue(focus(.repair, .continueFocus).source.contains("本局偏好"))
        XCTAssertEqual(focus(nil, .alternate).focus, .voice)
        XCTAssertEqual(focus(.voice, .alternate, fork: false).focus, .voice)
        XCTAssertEqual(focus(.voice, .alternate, role: .witness).focus, .voice)
    }

    func testOnlySameRoomSlotRoleAndEarlierSceneCanBeRecalled() {
        let scope = StudioDirector.Scope(room: UUID(), slot: 2)
        let prior = StudioDirector.Memory(scope: scope, scene: 4, role: .guide, focus: .voice, brief: false)
        XCTAssertEqual(prior.previous(in: scope, before: 6, as: .guide), .voice)
        XCTAssertNil(prior.previous(in: scope, before: 4, as: .guide))
        XCTAssertNil(prior.previous(in: scope, before: 2, as: .guide))
        XCTAssertNil(prior.previous(in: scope, before: 6, as: .keeper))
        XCTAssertNil(prior.previous(in: .init(room: UUID(), slot: 2), before: 6, as: .guide))
        XCTAssertNil(prior.previous(in: .init(room: scope.room, slot: 1), before: 6, as: .guide))
        let suggested = StudioDirector.advice(.init(), person: person, evidence: evidence,
                                              recommending: true, cue: nil, previous: .voice)
        XCTAssertTrue(suggested.text.contains("上回我提到了人物线"))
        XCTAssertFalse(suggested.text.contains("你选了"))
        let confirmed = StudioDirector.advice(.init(), person: person, evidence: evidence,
                                              recommending: true, cue: nil, previous: .voice, confirmed: .second)
        XCTAssertTrue(confirmed.text.contains("你选了第二条"))
        XCTAssertFalse(confirmed.text.contains("上回我提到了人物线"))
        XCTAssertFalse(confirmed.text.contains("先桥再雨"))
    }
}
#endif
