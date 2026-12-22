import XCTest
@testable import Questify
#if canImport(FoundationModels) && compiler(>=6.2)
import FoundationModels
#endif

final class RadioNarratorTests: XCTestCase {
    func testRulesUseWeatherBudgetAndOnlyKnownEvidence() {
        let rain = RadioNarrator.fallback(raining: true, minutes: 10, evidenceCount: 1)
        let sun = RadioNarrator.fallback(raining: false, minutes: 10, evidenceCount: 1)
        let revisit = RadioNarrator.fallback(raining: true, minutes: 35, evidenceCount: 1)
        let unknown = RadioNarrator.fallback(raining: true, minutes: 35, evidenceCount: 0)
        XCTAssertEqual(rain.branch, .repair)
        XCTAssertEqual(rain.speaker, "阿禾")
        XCTAssertTrue(rain.line.contains("电源"))
        XCTAssertEqual(sun.branch, .voice)
        XCTAssertEqual(sun.speaker, "小满")
        XCTAssertEqual(revisit.branch, .voice)
        XCTAssertFalse(revisit.usedModel)
        XCTAssertTrue(revisit.line.contains("先桥再雨最后灯"))
        XCTAssertLessThan(sun.line.count, revisit.line.count)
        XCTAssertEqual(unknown.branch, .repair)
        XCTAssertFalse(unknown.line.contains("先桥"))
        XCTAssertFalse(unknown.usedModel)
        XCTAssertTrue(unknown.sourceLabel.contains("规则"))
    }

    func testConstrainedChoiceCanSwitchTheActualBranchAndResumeWithoutRerolling() async throws {
        let base = RadioNarrator.fallback(raining: true, minutes: 10, evidenceCount: 1)
        let selected = await RadioNarrator.select(base) { prompt in
            XCTAssertTrue(prompt.contains("先桥再雨最后灯"))
            return ("voice", "personal")
        }
        XCTAssertNotEqual(selected.branch, base.branch)
        XCTAssertEqual(selected.speaker, "小满")
        XCTAssertTrue(selected.usedModel)
        XCTAssertTrue(selected.sourceLabel.contains("AI"))
        let data = try JSONEncoder().encode(selected)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains(selected.line))
        let restored = try JSONDecoder().decode(RadioNarrator.Cue.self, from: data)
        XCTAssertEqual(restored, selected)
        XCTAssertEqual(restored.line, selected.line)
    }

    func testUnknownOutputsOrRefusalCannotSupplyDialogueOrUnlockAnything() async {
        let base = RadioNarrator.fallback(raining: false, minutes: 35, evidenceCount: 0)
        let unsafe = await RadioNarrator.select(base) { prompt in
            XCTAssertFalse(prompt.contains("先桥"))
            return ("voice", "invented ending")
        }
        let unknown = await RadioNarrator.select(base) { _ in ("unlock", "direct") }
        let refusal = await RadioNarrator.select(base) { _ in throw CancellationError() }
        XCTAssertEqual(unsafe, base)
        XCTAssertEqual(unknown, base)
        XCTAssertEqual(refusal, base)
    }

    func testSlowRequestFallsBackWithoutChangingSavedChoice() async {
        let base = RadioNarrator.fallback(raining: true, minutes: 10, evidenceCount: 1)
        let result = await RadioNarrator.select(base, deadline: .milliseconds(10)) { _ in
            try await Task.sleep(for: .seconds(4))
            return ("voice", "direct")
        }
        XCTAssertEqual(result, base)
    }

    func testBilingualHeldOutIntentQuestions() {
        // Separate from training and threshold tuning. Abstention is preferable to a wrong detour.
        let voice = [
            "小满，最后你究竟叫了谁的名字？", "那段留言有收件人吗", "请问谁是你想念的人", "先听你的声音行不行",
            "你把那句话留给谁了呢", "你在向哪位朋友告别？", "有人能听清那声称呼吗", "可不可以说说那封信是寄给谁的",
            "What name were you calling?", "who was your message meant for",
            "who are you trying to reach", "I'd like to hear your voice again"
        ]
        let repair = [
            "请阿禾检查供电线路吧", "红色指示灯熄灭说明停电了吗", "录音机能否继续转动", "设备是不是已经损坏",
            "小满，能告诉我电压表的数值吗", "我比较关心电源开关", "当时是线路故障吗", "卷盘为什么还能动",
            "Is the recorder getting power?", "How can I check the voltage?",
            "did the machine lose power", "has the tape stopped spinning"
        ]
        let other = [
            "   ", "小满，我在。", "有没有提示呀？", "我想听个故事", "明天几号", "我看见了桥和雨",
            "完全没有头绪", "随便选一个吧", "Could you help?", "What time is it?", "bonjour", "👍🏻"
        ]
        for (questions, expected) in [(voice, RadioNarrator.Branch.voice), (repair, .repair)] {
            let accepted = questions.compactMap { RadioNarrator.intent(for: $0) }
            XCTAssertGreaterThanOrEqual(accepted.count, 10)
            XCTAssertTrue(accepted.allSatisfy { $0 == expected })
        }
        for question in other { XCTAssertNil(RadioNarrator.intent(for: question)) }
    }

    func testQuestionSelectsBeforeSystemModelAndOnlyChoiceIsStored() async throws {
        let voice = await RadioNarrator.narrate(raining: true, minutes: 10, evidenceCount: 1,
                                                question: "小满，这封信想要送给谁呀")
        let repair = await RadioNarrator.narrate(raining: false, minutes: 10, evidenceCount: 1,
                                                 question: "机器的电源是不是出了故障")
        XCTAssertEqual(voice.branch, .voice)
        XCTAssertEqual(repair.branch, .repair)
        for cue in [voice, repair] {
            XCTAssertTrue(cue.usedModel)
            XCTAssertEqual(cue.sourceLabel, "本机意图分类 · 剧本对白")
            let data = try JSONEncoder().encode(cue)
            let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            XCTAssertEqual(Set(fields.keys), ["branch", "tone", "brief", "raining", "sawRecording", "usedModel", "classified"])
            XCTAssertEqual(try JSONDecoder().decode(RadioNarrator.Cue.self, from: data), cue)
        }
    }

    func testLegacyBookmarkStillShowsOriginalSource() throws {
        let legacy = Data(#"{"branch":"voice","usedModel":true,"tone":"personal","raining":true,"brief":false,"sawRecording":true}"#.utf8)
        let cue = try JSONDecoder().decode(RadioNarrator.Cue.self, from: legacy)
        XCTAssertEqual(cue.sourceLabel, "端上 AI 选线 · 剧本对白")
        XCTAssertEqual(cue.branch, .voice)
        XCTAssertNil(RadioNarrator.intent(for: ""))
        XCTAssertNil(RadioNarrator.intent(for: "我想问问人声和设备"))
    }

    // Runs on every host: when the system model rejects the request (ModelManagerServices 1026, an
    // unsupported locale or feature, a transport failure) or answers outside the schema, the player
    // gets the authored rules cue at once instead of waiting out the deadline.
    func testModelFailureOrUnsupportedAnswerKeepsAuthoredFallbackWithoutWaiting() async {
        let base = RadioNarrator.fallback(raining: true, minutes: 35, evidenceCount: 1)
        let manager = NSError(domain: "ModelManagerServices.ModelManagerError", code: 1026)
        let failures: [NSError] = [
            manager,
            NSError(domain: "FoundationModels.LanguageModelSession.GenerationError", code: -1,
                    userInfo: [NSMultipleUnderlyingErrorsKey: [manager]]),
            NSError(domain: NSCocoaErrorDomain, code: CocoaError.featureUnsupported.rawValue),
            NSError(domain: NSURLErrorDomain, code: NSURLErrorUnsupportedURL)
        ]
        for failure in failures {
            let started = ContinuousClock.now
            let cue = await RadioNarrator.select(base, deadline: .seconds(30)) { _ in throw failure }
            XCTAssertEqual(cue, base, failure.domain)
            XCTAssertFalse(cue.usedModel)
            XCTAssertEqual(cue.sourceLabel, "本地规则选线 · 剧本对白")
            XCTAssertLessThan(ContinuousClock.now - started, .seconds(10), "fallback waited for the deadline")
        }
        for answer in [("unsupported", "direct"), ("voice", "unsupported"), ("", "")] {
            let cue = await RadioNarrator.select(base, deadline: .seconds(30)) { _ in answer }
            XCTAssertEqual(cue, base, "\(answer)")
        }
    }

    #if targetEnvironment(simulator)
    // Only classify the independent system probe, never errors from the game's own request.
    private static func modelManagerProbeFailed(_ error: Error, depth: Int = 0) -> Bool {
        let value = error as NSError
        if value.domain == "ModelManagerServices.ModelManagerError" { return value.code == 1026 }
        guard depth < 3, value.domain == "FoundationModels.LanguageModelSession.GenerationError",
              value.underlyingErrors.count == 1, let nested = value.underlyingErrors.first else { return false }
        return modelManagerProbeFailed(nested, depth: depth + 1)
    }

    func testSimulatorProbeRecognizesOnlyTheIsolatedManagerFailure() {
        let manager = NSError(domain: "ModelManagerServices.ModelManagerError", code: 1026)
        let unrelated = NSError(domain: "AnotherManager", code: 1026)
        func wrap(_ errors: [NSError]) -> NSError {
            NSError(domain: "FoundationModels.LanguageModelSession.GenerationError", code: -1,
                    userInfo: [NSMultipleUnderlyingErrorsKey: errors])
        }
        XCTAssertTrue(Self.modelManagerProbeFailed(wrap([wrap([manager])])))
        XCTAssertFalse(Self.modelManagerProbeFailed(wrap([unrelated])))
        XCTAssertFalse(Self.modelManagerProbeFailed(wrap([manager, unrelated])))
        XCTAssertFalse(Self.modelManagerProbeFailed(wrap([])))
        XCTAssertFalse(Self.modelManagerProbeFailed(NSError(domain: manager.domain, code: 1025)))
        // A single nested cause can also arrive through NSUnderlyingErrorKey.
        let single = NSError(domain: "FoundationModels.LanguageModelSession.GenerationError", code: -1,
                             userInfo: [NSUnderlyingErrorKey: manager])
        XCTAssertTrue(Self.modelManagerProbeFailed(single))
        XCTAssertTrue(Self.modelManagerProbeFailed(manager))
    }
    #endif

    func testOnDeviceModelWhenAvailable() async throws {
        #if canImport(FoundationModels) && compiler(>=6.2)
        if #available(iOS 26.0, macOS 26.0, *),
           case .available = SystemLanguageModel.default.availability,
           SystemLanguageModel.default.supportsLocale(Locale(identifier: "zh-Hans")) {
            #if targetEnvironment(simulator)
            // Hosted iOS can report availability while its system session cannot start.
            let probeError: String?
            do {
                _ = try await LanguageModelSession().respond(to: "请回答数字一。")
                probeError = nil
            } catch LanguageModelSession.GenerationError.assetsUnavailable(_) {
                probeError = "model assets unavailable"
            } catch LanguageModelSession.GenerationError.unsupportedLanguageOrLocale(_) {
                // Availability and supportsLocale can both pass while the hosted session refuses zh-Hans.
                probeError = "unsupported language or locale"
            } catch {
                guard Self.modelManagerProbeFailed(error) else { throw error }
                probeError = "ModelManagerServices 1026"
            }
            #endif
            let cue = await RadioNarrator.narrate(raining: true, minutes: 35, evidenceCount: 1)
            #if targetEnvironment(simulator)
            if let probeError, !cue.usedModel {
                guard cue == RadioNarrator.fallback(raining: true, minutes: 35, evidenceCount: 1) else {
                    return XCTFail("Unavailable model changed the authored fallback")
                }
                throw XCTSkip("Simulator probe failed (\(probeError)); fallback verified, live model NOT verified")
            }
            #endif
            XCTAssertTrue(cue.usedModel, "Rules fallback does not verify live model selection")
            XCTAssertEqual(cue.sourceLabel, "端上 AI 选线 · 剧本对白")
            XCTAssertTrue(cue.line.contains("先桥再雨最后灯"))
            return
        }
        #endif
        throw XCTSkip("Chinese on-device model unavailable on this host")
    }

    func testCustomDirectorSeesOnlyTheNewStoryAndPersistsNoText() async throws {
        let direction = RadioNarrator.Direction(person: "画家留下的信", evidence: "颜料瓶上的标签")
        let question = "昨天是谁拿走了画框"
        let context = direction.context(raining: true, minutes: 10, question: question)
        let cue = await RadioNarrator.select(RadioNarrator.fallback(raining: true, minutes: 10, evidenceCount: 0), context: context) { input in
            XCTAssertTrue(input.contains(question) && input.contains("画家") && input.contains("颜料瓶"))
            XCTAssertTrue(input.contains("雨天室内") && input.contains("10分钟"))
            XCTAssertFalse(input.contains("旧电台") || input.contains("小满"))
            return ("repair", "direct")
        }
        XCTAssertEqual(cue.branch, .repair)
        let saved = String(decoding: try JSONEncoder().encode(cue), as: UTF8.self)
        XCTAssertFalse(saved.contains("画家") || saved.contains(question) || saved.contains("颜料瓶"))
    }
}
