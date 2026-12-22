import CheinDesign
import CoreGraphics
import Foundation
import Testing
@testable import L19Games

private let pngURL = "data:image/png;base64," + Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]).base64EncodedString()
private let jpegURL = "data:image/jpeg;base64," + Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00]).base64EncodedString()
private let phone = CGSize(width: 393, height: 852)

private func rectMessage(_ button: String, kind: String = "share", id: Any = 1) -> [String: Any] {
    [
        "v": 1, "id": id, "kind": kind, "button": button,
        "rect": ["x": 17.5, "y": 214, "width": 357.5, "height": 333],
        "viewport": ["width": 393, "height": 852],
    ]
}

@Test func onlyTheThreeCityGamesGetThePictureScript() {
    #expect(L19GamePicture.game(for: "monopoly") == "monopoly")
    #expect(L19GamePicture.game(for: "city-fog") == "mist")
    #expect(L19GamePicture.game(for: "orienteering") == "world")
    #expect(L19GamePicture.game(for: "orient-world") == "world")
    // play-session keeps its real plays unchanged.
    #expect(L19GamePicture.game(for: "play-session") == nil)
    #expect(L19GamePicture.game(for: "play-nav") == nil)
    #expect(L19GamePicture.game(for: "") == nil)
}

@Test func scriptCallsThePageFunctionWithTheGameKey() {
    #expect(L19GamePicture.script(game: "world")?.hasSuffix("})('world');") == true)
    #expect(L19GamePicture.script(game: "mist")?.hasPrefix("(function (GAME) {") == true)
    #expect(L19GamePicture.script(game: "world');alert(1);('") == nil)
    #expect(L19GamePicture.script(game: "play-session") == nil)
}

@Test func pageScriptKeepsToItsOwnChannelAndReadsNothingPrivate() {
    let page = L19GamePicture.page
    // The script takes the handler table once (`hs`) and keeps only `hs.cheinPicture` (`h`).
    let count = { (text: String) in page.components(separatedBy: text).count - 1 }
    #expect(count("window.webkit.messageHandlers") == 1)
    #expect(count("messageHandlers") == 1)
    #expect(count("hs.cheinPicture") == 1)
    let handlerReads = (try? NSRegularExpression(pattern: #"\bhs\s*(\.|\[)"#))
        .map { $0.numberOfMatches(in: page, range: NSRange(page.startIndex..., in: page)) }
    #expect(handlerReads == 1, "no other message handler is read from hs, by name or by index")
    #expect(count(".postMessage(") == count("h.postMessage("), "only the cheinPicture handler is posted to")
    #expect(count("h.postMessage(") >= 1)
    #expect(page.contains("12 * 1024 * 1024"))
    for word in ["geolocation", "localStorage", "fetch(", "XMLHttpRequest", "location.href", "document.cookie", "Audio("] {
        #expect(page.contains(word) == false, "\(word)")
    }
}

@Test func everyButtonBelongsToOneGameAndHasASource() {
    for (name, button) in L19GamePicture.buttons {
        let game = name.split(separator: ".").first.map(String.init) ?? ""
        #expect(["monopoly", "mist", "world"].contains(game), "\(name)")
        #expect(button.canvas || button.snapshot, "\(name)")
        #expect(L19GamePicture.page.contains("'\(name)'"), "\(name) is posted by the page script")
    }
}

@Test func decodesASnapshotRequest() {
    let request = L19GamePicture.decode(rectMessage("monopoly.deed"), game: "monopoly")
    #expect(request == L19GamePicture.Request(
        id: 1, kind: .share, button: "monopoly.deed",
        source: .snapshot(CGRect(x: 17.5, y: 214, width: 357.5, height: 333), viewport: phone)
    ))
}

@Test func decodesTheGamesOwnPicture() {
    let message: [String: Any] = ["v": 1, "id": 7, "kind": "save", "button": "world.xmas-save", "image": jpegURL]
    let request = L19GamePicture.decode(message, game: "world")
    #expect(request?.kind == .save)
    #expect(request?.source == .image(Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00])))
    // The sign card may come either way.
    let sign: [String: Any] = ["v": 1, "id": 8, "kind": "save", "button": "world.sign", "image": pngURL]
    #expect(L19GamePicture.decode(sign, game: "world") != nil)
    #expect(L19GamePicture.decode(rectMessage("world.sign", kind: "save"), game: "world") != nil)
}

@Test func refusesMessagesOutsideTheContract() {
    // another game's button, an unknown button, a wrong kind, a wrong version
    #expect(L19GamePicture.decode(rectMessage("monopoly.deed"), game: "world") == nil)
    #expect(L19GamePicture.decode(rectMessage("world.everything"), game: "world") == nil)
    #expect(L19GamePicture.decode(rectMessage("monopoly.deed", kind: "save"), game: "monopoly") == nil)
    #expect(L19GamePicture.decode(rectMessage("monopoly.deed", kind: "print"), game: "monopoly") == nil)
    var old = rectMessage("mist.walk")
    old["v"] = 2
    #expect(L19GamePicture.decode(old, game: "mist") == nil)
    // not a dictionary, odd ids
    #expect(L19GamePicture.decode("share", game: "mist") == nil)
    #expect(L19GamePicture.decode(rectMessage("mist.walk", id: 0), game: "mist") == nil)
    #expect(L19GamePicture.decode(rectMessage("mist.walk", id: 1.5), game: "mist") == nil)
    #expect(L19GamePicture.decode(rectMessage("mist.walk", id: "1"), game: "mist") == nil)
    #expect(L19GamePicture.decode(rectMessage("mist.walk", id: 2_000_000), game: "mist") == nil)
    // a snapshot-only button never takes a data URL, a canvas-only button never takes a rectangle
    let image: [String: Any] = ["v": 1, "id": 2, "kind": "share", "button": "mist.walk", "image": pngURL]
    #expect(L19GamePicture.decode(image, game: "mist") == nil)
    #expect(L19GamePicture.decode(rectMessage("world.xmas-save", kind: "save"), game: "world") == nil)
    // a broken rectangle
    var flat = rectMessage("mist.walk")
    flat["rect"] = ["x": 0, "y": 0, "width": 0, "height": 10]
    #expect(L19GamePicture.decode(flat, game: "mist") == nil)
    var endless = rectMessage("mist.walk")
    endless["rect"] = ["x": 0, "y": 0, "width": Double.infinity, "height": 10]
    #expect(L19GamePicture.decode(endless, game: "mist") == nil)
    var noViewport = rectMessage("mist.walk")
    noViewport["viewport"] = nil
    #expect(L19GamePicture.decode(noViewport, game: "mist") == nil)
}

@Test func messageIDIsReadEvenWhenTheRestIsRefused() {
    #expect(L19GamePicture.messageID(["id": 42, "button": "nope"] as [String: Any]) == 42)
    #expect(L19GamePicture.messageID(["id": -1] as [String: Any]) == nil)
    #expect(L19GamePicture.messageID([:] as [String: Any]) == nil)
    #expect(L19GamePicture.messageID(3) == nil)
}

@Test func dataURLsAreLimitedToPNGAndJPEGUnderTwelveMegabytes() {
    #expect(L19GamePicture.imageData(fromDataURL: pngURL) != nil)
    #expect(L19GamePicture.imageData(fromDataURL: jpegURL) != nil)
    #expect(L19GamePicture.imageData(fromDataURL: "data:image/gif;base64,R0lGODlhAQABAAAAACw=") == nil)
    #expect(L19GamePicture.imageData(fromDataURL: "data:image/svg+xml;base64,PHN2Zz4=") == nil)
    #expect(L19GamePicture.imageData(fromDataURL: "data:image/png;base64,not base64") == nil)
    // a PNG label on bytes that are not a PNG
    #expect(L19GamePicture.imageData(fromDataURL: "data:image/png;base64," + Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00]).base64EncodedString()) == nil)
    let limit = L19GamePicture.maxDataURLLength
    #expect(limit == 12 * 1024 * 1024)
    let padding = String(repeating: "A", count: limit - pngURL.utf8.count + 1)
    #expect(L19GamePicture.imageData(fromDataURL: pngURL + padding) == nil)
}

@Test func snapshotRectangleMustLieInsideTheWebView() {
    let bounds = CGSize(width: 393, height: 852)
    let card = CGRect(x: 17.5, y: 214, width: 357.5, height: 333)
    #expect(L19GamePicture.snapshotRect(card, viewport: phone, bounds: bounds) == card)
    // the page's CSS pixels are scaled to the view's points
    let wide = L19GamePicture.snapshotRect(CGRect(x: 0, y: 0, width: 980, height: 980), viewport: CGSize(width: 980, height: 2124), bounds: bounds)
    #expect(wide.map { abs($0.width - 393) < 0.001 } == true)
    // half a point of rounding is clipped, anything more is refused
    #expect(L19GamePicture.snapshotRect(CGRect(x: -0.4, y: 0, width: 393.4, height: 100), viewport: phone, bounds: bounds)?.minX == 0)
    #expect(L19GamePicture.snapshotRect(CGRect(x: -20, y: 0, width: 100, height: 100), viewport: phone, bounds: bounds) == nil)
    #expect(L19GamePicture.snapshotRect(CGRect(x: 0, y: 800, width: 100, height: 100), viewport: phone, bounds: bounds) == nil)
    #expect(L19GamePicture.snapshotRect(CGRect(x: 10, y: 10, width: 5, height: 100), viewport: phone, bounds: bounds) == nil)
    #expect(L19GamePicture.snapshotRect(card, viewport: .zero, bounds: bounds) == nil)
    #expect(L19GamePicture.snapshotRect(card, viewport: phone, bounds: .zero) == nil)
}

@Test func doneScriptOnlyCarriesTheNumber() {
    #expect(L19GamePicture.doneScript(id: 12) == "window.__cheinPicture && window.__cheinPicture.done(12);")
}

@Test @MainActor func saveOutcomesSayOnlyWhatHappened() {
    #expect(L19GamePicture.note(for: .saved).copy.zh == "已保存到相册")
    #expect(L19GamePicture.note(for: .saved).copy.en == "Saved to Photos")
    #expect(L19GamePicture.note(for: .saved).haptic == .success)
    #expect(L19GamePicture.note(for: .denied).copy.zh == "没有保存，请在设置里允许添加到相册")
    #expect(L19GamePicture.note(for: .failed).copy == L19GamePicture.notSaved)
    #expect(L19GamePicture.failed.zh == "图片生成失败")
    #expect(L19GamePicture.failed.en == "Picture not created")
}
