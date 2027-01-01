#if DEBUG && targetEnvironment(simulator) && canImport(UIKit)
import CheinAssets
import CheinDesign
import CoreText
import Metal
import Observation
import SRCore
import SRQuestions
import SRSamples
import SRStory
import SwiftUI
import XCTest
@testable import L22StoryRun

private struct CaptureService: RunService {
    let snapshot: RunSnapshot
    func state() async throws -> RunSnapshot { snapshot }
    func send(_ act: RunAct) async throws -> RunSnapshot { throw RunFailure.offline }
}

/// Only the input is synthetic. No gallery, local judge, real account or persisted answers.
@MainActor @Observable final class StoryCaptureSource: StoryRunSource {
    private(set) var page: StoryRunPage
    private let ask: QZQuestion?
    private let station: Bool

    init(_ id: String, run: RunState, pictures: [URL]) {
        let plain = id.hasPrefix("plain-")
        let kind = QZKind.allCases.first { id == "q-\($0.rawValue)" || (["q-choice-dot", "plain-choice"].contains(id) && $0 == .choice) }
        var question = kind.map { QZSamples.short($0) }
        if kind == .image {
            let items = pictures.enumerated().map { QZItem(id: "o\($0.offset)", text: "", image: $0.element) }
            question = QZQuestion(id: "image", title: "哪张照片是在夜里拍的？", body: .image(items), canHint: true)
        }
        if let body = question?.body, case .order(let items, _) = body { question?.body = .order(items, word: nil) }
        ask = question
        station = id == "station"
        let samples = StorySample.chapters()
        let chapterID = run.road.chapterId ?? "current"
        let finished = id == "story-whole-end"
        let chapters = (1...7).map { number -> StoryChapter in
            let name = StorySample.everyStop[number - 1].name
            let state: StoryStop.State = finished || number == 1 ? .done(.none)
                : number == 2 ? (kind == nil ? .open : .arrived) : .locked("")
            var blocks = [StoryBlock]()
            if number == 2 && ["story-open", "plain-story", "pickup"].contains(id) {
                blocks.append(StoryBlock(id: "picture", kind: .image(pictures.first, alt: name, aspect: 1.5)))
                blocks.append(StoryBlock(id: "line", kind: .text(StorySample.subtitle)))
            }
            blocks.append(StoryBlock(id: "stop-\(number)", kind: .stop(StoryStop(id: number, name: name, state: state))))
            var chapter = StoryChapter(id: number == 2 ? chapterID : "chapter-\(number)", number: number,
                                       name: number <= samples.count ? samples[number - 1].name : name, blocks: blocks)
            chapter.readable = finished || number <= 2
            return chapter
        }
        let stops = chapters.flatMap { chapter in
            chapter.blocks.compactMap { block -> StoryToolsStop? in
                guard case .stop(let stop) = block.kind else { return nil }
                return StoryToolsStop(id: stop.id, name: stop.name, chapterID: chapter.id, done: finished || stop.id == 1)
            }
        }
        let tools = StoryToolsRead(scope: "capture-\(id)-\(UUID().uuidString)", topic: StorySample.title, stops: stops, chapterID: chapterID,
                                   run: plain ? nil : run, pet: .peng,
                                   bag: plain || id == "pickup" ? StoryThemeBag() : nil)
        page = StoryRunPage(title: StorySample.title, chapters: chapters, ending: StorySample.perfect(.peng),
                            said: StorySample.said, isFinished: finished, run: run.sessionId, tools: tools)
    }

    func screen(_ id: String, look: Look, run: RunState, questionShown: @escaping () -> Void) async -> AnyView {
        if id == "bag" {
            return AnyView(StoryToolsSheet(kind: .bag, data: page.tools).environment(\.storySkin, StorySkin(look)))
        }
        if id == "chapters" {
            let trail = StoryTrail(page.chapters, current: page.chapters[1].id)
            return AnyView(StoryChaptersSheet(trail: trail, select: { _ in }).environment(\.storySkin, StorySkin(look)))
        }
        let store = RunStore(service: CaptureService(snapshot: id.hasPrefix("plain-") ? .off : .on(run)))
        await store.reload()
        let stop = ask != nil && ask?.body.kind != .story ? 2 : nil
        return AnyView(StoryRunView(source: self, store: store, look: look, palette: .standard, picked: nil,
                                    haptics: false, outbox: QZMemoryOutbox(), actions: StoryRunActions(leave: {}, bag: {}))
            .resumingForCapture(stop: stop, pet: id == "pet", questionShown: questionShown)
            .task {
                guard id == "pickup", (try? await Task.sleep(for: .milliseconds(2600))) != nil else { return }
                // One confirmed inventory change. The host owns notice timing and visibility.
                let item = StoryThing(source: .theme("tape"), name: "录音带", effect: .keepsake)
                self.page.tools?.bag = StoryThemeBag(items: [item], used: 1)
            })
    }

    func refresh() async {}
    func arrive(_ stop: Int) async {}
    func question(_ stop: Int) -> StoryRunQuestion? { stop == 2 ? ask.map { StoryRunQuestion($0) } : nil }
    func openOther(_ stop: Int) { XCTFail("Unexpected fallback at \(stop)") }
    func submit(_ stop: Int, _ request: QZSession.Request) async -> QZSubmitResult { .offline }
    func hint(_ stop: Int) async -> String? { nil }
    func finished(_ stop: Int, _ result: QZFinished) {}
    func radar(_ stop: Int) -> StoryRadarSpot? { station && stop == 2 ? .sample() : nil }

    // Validate the actual SwiftPM bundles, including the shader entry points used by SwiftUI.
    private static let library = try? MTLCreateSystemDefaultDevice()?.makeDefaultLibrary(bundle: StoryRunView.captureBundle)

    static func pictures(for plan: StoryCapturePlan, name: String) async -> [URL]? {
        var urls: [URL] = []
        var missing = plan.shaders.filter { library?.makeFunction(name: $0) == nil }
        for file in plan.pictures {
            guard let url = CheinVendorFile.url(file),
                  await CheinImagePipeline.shared.image(.remote(url), points: .zero, scale: 0) != nil else {
                missing.append(file)
                continue
            }
            urls.append(url)
        }
        guard missing.isEmpty else {
            XCTFail("\(name) missing or undecodable: \(missing.joined(separator: ", "))")
            return nil
        }
        return urls
    }

    static func checkCommonAssets() async {
        for file in ["CYWenKai-Regular.ttf", "NotoSerifSC-Regular.otf", "NotoSerifSC-Bold.otf"] {
            guard let url = StoryCapturePlan.testBundle.url(forResource: file, withExtension: nil, subdirectory: "CaptureFonts") else {
                XCTFail("Missing capture font: \(file)")
                continue
            }
            _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        SkinFont.prepare()
        _ = Font.cheinSerif(18, relativeTo: .body)
        for font in ["CYWenKai-Regular", "NotoSerifSC-Regular", "NotoSerifSC-Bold", "NotoSerifSC-Black", "MaShanZheng-Regular"] {
            XCTAssertEqual(CTFontCopyPostScriptName(CTFontCreateWithName(font as CFString, 12, nil)) as String, font)
        }
        let still = await CheinImagePipeline.shared.image(.bundle("story-run/peng-still.webp"), points: .zero, scale: 0)
        XCTAssertNotNil(still, "Missing or undecodable peng-still.webp")
    }
}
#endif
