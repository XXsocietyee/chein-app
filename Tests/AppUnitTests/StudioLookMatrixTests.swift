import XCTest
import SwiftUI
import UIKit
@testable import Questify

/// Initial-frame coverage only. No camera, motion, microphone, remote art, audio, timer
/// completion, score or action is supplied. Unavailable-device states are part of this test.
@MainActor final class StudioLookMatrixTests: XCTestCase {
    /// Same public, unplayed shape as ParityShotsGameTransport. This transport has no
    /// underlying network client and cannot accept an action or report completion.
    private final class Opening: HTTPTransport {
        let key: String
        let segment: PlayWireValue
        var requests = 0

        init(key: String, segment: PlayWireValue) {
            self.key = key
            self.segment = segment
        }

        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests += 1
            guard requests == 1, request.httpMethod == "POST",
                  request.url?.absoluteString == "https://studio-look.test/api/play/advanced/start"
            else { throw APIError.invalidRequest }
            let opening: PlayWireValue = .object([
                "sessionId": .int(1), "activityId": .int(41), "topicId": .int(71), "nodeId": .int(701),
                "version": .int(1), "status": .string("RUNNING"), "readyForBase": .bool(false),
                "playKit": .object([key: segment])
            ])
            return (try JSONEncoder().encode(PlayWireValue.object(["code": .int(200), "data": opening])), 200)
        }
    }

    func testEveryKitRendersAnOfflineOpeningInAllFourLooks() async throws {
        let kinds = PlayKitScreenKind.allCases
        let sections = Set(PlayClientCapabilities.gameSections(nativeGames: true))
        let styles = CYThemeLook.Style.allCases
        XCTAssertEqual(styles.count, 4)
        XCTAssertEqual(sections.count, 42)
        try XCTSkipUnless(NativeR2Flags.games, "Native game rendering is disabled for this test host")
        let owner = try PlayExperienceSession(accountID: 1, epoch: 1, namespace: "look-matrix", token: "offline")
        let configuration = try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://studio-look.test/")))
        var rendered = Set<String>()
        for kind in kinds {
            let transport = Opening(key: kind.rawValue, segment: try segment(for: kind))
            let service = PlayExperienceService(configuration: configuration, transport: transport, enabled: [.reads, .advanced])
            let model = PlayAdvancedCoordinator(activityID: 41, topicID: 71, nodeID: 701, service: service,
                                                recovery: PlayMemoryAdvancedRecovery(), currentSession: { owner })
            await model.start()
            let state = try XCTUnwrap(model.state, kind.rawValue)
            XCTAssertEqual(PlayKitScreenKind.present(in: state), [kind])
            XCTAssertTrue(model.isCurrent, kind.rawValue)
            XCTAssertFalse(ChapterInlineKitSelection.complete(kind, in: state), kind.rawValue)
            for style in styles {
                let key = style.rawValue + "/game." + kind.rawValue.lowercased()
                try autoreleasepool {
                    let screen = PlayKitScreen(model: model, kind: kind, presentation: .inline)
                    XCTAssertTrue(screen.usesNativeGame, key)
                    try render(screen, skin: NativeGameSkin.name(for: kind), style: style, key: key)
                    rendered.insert(key)
                }
            }
            XCTAssertEqual(transport.requests, 1, kind.rawValue)
            XCTAssertNil(model.pending)
        }
        // UG-01 is mounted separately in PlayAdvancedView and has no PlayKitScreenKind.
        let letters: PlayWireValue = .object([
            "title": .string("门楣上的字"), "inputMode": .string("pool"), "length": .int(3),
            "slots": .array([
                .object(["i": .int(0), "kind": .string("PREFILLED"), "ch": .string("灯")]),
                .object(["i": .int(1), "kind": .string("BLANK")]),
                .object(["i": .int(2), "kind": .string("BLANK")])
            ]),
            "pool": .array(["塔", "门", "楼", "夜"].map(PlayWireValue.string))
        ])
        for style in styles {
            let key = style.rawValue + "/game.hangman"
            try autoreleasepool {
                let screen = PlayKitHangmanView(projection: PlayKitHangmanProjection(segment: letters),
                                                submit: { _ in XCTFail("Unexpected hangman action") }, segment: letters)
                try render(screen, skin: .qadark, style: style, key: key)
                rendered.insert(key)
            }
        }
        XCTAssertEqual(rendered, Set(styles.flatMap { style in sections.map { style.rawValue + "/" + $0 } }))
    }

    /// Use the real stage modifier to paint the background. Check actual sRGB pixels
    /// at the unoccupied edge and high-contrast foreground inside the component.
    private func render<Content: View>(_ screen: Content, skin: NativeGameSkin.Name,
                                       style: CYThemeLook.Style, key: String) throws {
        let look = CYThemeLook(style: style)
        let view = screen.padding(12).nativeGameStageSurface(skin)
            .frame(width: 390, height: 844).cyThemePlay(look)
            .environment(\.locale, Locale(identifier: "zh-Hans"))
        // ImageRenderer omits UIKit controls. Render an isolated host at the real stage size.
        let host = UIHostingController(rootView: view)
        host.safeAreaRegions = []
        let bounds = CGRect(x: 0, y: 0, width: 390, height: 844)
        host.view.frame = bounds
        host.view.backgroundColor = .clear
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        let format1x = UIGraphicsImageRendererFormat()
        format1x.scale = 1
        let snapshot = UIGraphicsImageRenderer(bounds: bounds, format: format1x).image { _ in
            XCTAssertTrue(host.view.drawHierarchy(in: bounds, afterScreenUpdates: true), key)
        }
        let image = try XCTUnwrap(snapshot.cgImage, key)
        XCTAssertEqual(image.width, 390, key)
        XCTAssertEqual(image.height, 844, key)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let format = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        let canvas = try XCTUnwrap(CGContext(data: nil, width: 390, height: 844, bitsPerComponent: 8,
                                             bytesPerRow: 390 * 4, space: space, bitmapInfo: format), key)
        canvas.draw(image, in: CGRect(x: 0, y: 0, width: 390, height: 844))
        let pixels = try XCTUnwrap(canvas.data, key).assumingMemoryBound(to: UInt8.self)
        let bg = look.colors.bg
        let r = Int((bg.r * 255).rounded()), g = Int((bg.g * 255).rounded()), b = Int((bg.b * 255).rounded())
        var edge = 0, marks = 0
        for y in stride(from: 4, to: 840, by: 4) {
            let row = pixels.advanced(by: y * 390 * 4)
            if abs(Int(row[8]) - r) <= 1 && abs(Int(row[9]) - g) <= 1 &&
                abs(Int(row[10]) - b) <= 1 && row[11] == 255 { edge += 1 }
            for x in stride(from: 14, to: 376, by: 4) {
                let offset = x * 4
                if abs(Int(row[offset]) - r) + abs(Int(row[offset + 1]) - g) + abs(Int(row[offset + 2]) - b) > 180 {
                    marks += 1
                }
            }
        }
        if edge < 180 || marks < 10 {
            let artifact = XCTAttachment(image: UIImage(cgImage: image))
            artifact.name = key
            add(artifact)
        }
        XCTAssertGreaterThanOrEqual(edge, 180, "Theme stage missing: \(key)")
        XCTAssertGreaterThanOrEqual(marks, 10, "No visible opening content: \(key)")
    }

    /// Keep author-only fields and answer keys out of the view. Pull timing parameters
    /// from the editor's real presets, then add public prompt/option shapes for each kit.
    private func segment(for kind: PlayKitScreenKind) throws -> PlayWireValue {
        let prompt: PlayWireValue = .string("渡口的信号")
        var data: [String: PlayWireValue] = ["title": prompt, "kicker": prompt]
        if let preset = TemplateAdvancedDraft.defaults[kind.rawValue] {
            let defaults = try JSONDecoder().decode(PlayWireValue.self, from: JSONEncoder().encode(preset))
            for key in ["rounds", "goalMs", "goal", "seconds", "targetSeconds", "toleranceMs", "diceCount", "drawCount"] {
                if let value = defaults[key].integer, value > 0 { data[key] = .int(value) }
            }
        }
        let choices: PlayWireValue = .array([
            .object(["id": .string("a"), "key": .string("a"), "label": .string("渡船")]),
            .object(["id": .string("b"), "key": .string("b"), "label": .string("灯塔")])
        ])
        switch kind {
        case .qa, .imageGuess, .predict:
            data["question"] = prompt; data["options"] = choices; data["mode"] = .string("PICK")
        case .sort, .classify, .pricePair:
            data["items"] = choices; data["bins"] = choices
        case .match:
            data["left"] = choices; data["right"] = choices
        case .branch:
            data["currentStep"] = .object(["id": .string("start"), "text": prompt, "options": choices])
        case .blindTaste, .silentOrder: data["options"] = choices
        case .barter:
            data["items"] = .array([.object(["id": .string("clip"), "name": .string("回形针")]),
                                    .object(["id": .string("cup"), "name": .string("杯子")])])
            data["start"] = .array([.string("clip")])
            data["goals"] = .array([.object(["id": .string("g"), "need": .string("cup"), "label": .string("杯子")])])
            data["offers"] = .array([.object(["id": .string("o"), "key": .string("A"),
                                               "give": .string("clip"), "get": .string("cup")])])
        case .mixer, .musicCorner: data["tracks"] = choices
        case .scratchCard: data["coverLabel"] = .string("刮开纸条"); data["threshold"] = .number(0.5)
        case .jigsaw: data["rows"] = .int(2); data["cols"] = .int(2)
        case .hiddenObject: data["total"] = .int(2)
        case .scan: data["kind"] = .string("TEXT")
        case .photoCheck: data["shotNote"] = .string("拍下灯塔")
        case .compass: data["bearing"] = .int(250); data["tolerance"] = .int(15); data["holdSeconds"] = .int(3)
        case .steps, .walk: data["goal"] = .int(1000)
        case .profile: data["questions"] = .array([.object(["key": .string("name"), "label": .string("称呼")])])
        case .trueFalse, .typeIn: data["question"] = prompt
        case .estimate: data["unit"] = .string("米")
        case .bingo, .compare, .slowTask, .timeWindow, .note, .diyName, .dailySign, .random, .coinFlip,
             .diceRoll, .reaction, .ballShake, .quietHold, .countdown, .stopwatch, .shout: break
        }
        return .object(data)
    }
}
