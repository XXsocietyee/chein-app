import CoreGraphics
import Foundation
import Testing
#if canImport(CoreImage)
import CoreImage
#endif
@testable import L09ClubOffice

// station-codes (ui2-1222): page count per size and left-out codes, the code format, which two stations to swap,
// and a generated code decoded again from the PDF at print size.

private func stations(_ n: Int) -> [StationCodesStation] {
    (0..<n).map { StationCodesStation(id: "n\($0 + 1)", number: $0 + 1, name: "站\($0 + 1)", code: "CHEIN-TEST\($0 + 1)AB") }
}

// MARK: pages

@Test func sheetsForEachSize() {
    #expect(StationCodesSize.four.sheets(for: 4) == 1)
    #expect(StationCodesSize.four.sheets(for: 5) == 2)
    #expect(StationCodesSize.one.sheets(for: 4) == 4)
    #expect(StationCodesSize.stickers.sheets(for: 12) == 1)
    #expect(StationCodesSize.stickers.sheets(for: 14) == 2)
    #expect(StationCodesSize.four.sheets(for: 14) == 4)
    #expect(StationCodesSize.one.sheets(for: 14) == 14)
    for size in StationCodesSize.allCases { #expect(size.sheets(for: 0) == 0) }
}

@Test func leftOutCodesAreNotPrinted() {
    let all = stations(14)
    let pages = StationCodesPrintList.pages(all, leftOut: ["n2", "n6"], size: .stickers)
    #expect(pages.count == 1)
    #expect(pages[0].count == 12)
    #expect(pages[0].contains { $0.id == "n2" } == false)
    #expect(StationCodesPrintList.pages(all, leftOut: Set(all.map(\.id)), size: .four).isEmpty)
    #expect(StationCodesPrintList.pages(stations(4), leftOut: ["n1"], size: .four).map(\.count) == [3])
    #expect(StationCodesPrintList.pages(stations(4), leftOut: ["n1"], size: .one).count == 3)
}

@Test func cellsFollowTheSize() {
    func cell(_ size: StationCodesSize, _ i: Int) -> [Int] { let c = size.cell(of: i); return [c.sheet, c.column, c.row] }
    #expect(cell(.four, 3) == [0, 1, 1])
    #expect(cell(.four, 4) == [1, 0, 0])
    #expect(cell(.stickers, 3) == [0, 0, 1])
    #expect(cell(.one, 2) == [2, 0, 0])
}

// MARK: format

@Test func codeFormat() {
    #expect(StationCodesFormat.isValid("CHEIN-ABC"))
    #expect(StationCodesFormat.isValid("CHEIN-" + String(repeating: "Z", count: 24)))
    #expect(StationCodesFormat.isValid("CHEIN-K7Q2M9"))
    #expect(!StationCodesFormat.isValid("CHEIN-AB"))
    #expect(!StationCodesFormat.isValid("CHEIN-" + String(repeating: "Z", count: 25)))
    #expect(!StationCodesFormat.isValid("chein-abc"))
    #expect(!StationCodesFormat.isValid("CHEIN-ab1"))
    #expect(!StationCodesFormat.isValid("CHEIN-AB C"))
    #expect(!StationCodesFormat.isValid("CHEIN-ÄBC"))
    #expect(!StationCodesFormat.isValid("https://example.com/CHEIN-ABC"))
    #expect(!StationCodesFormat.isValid("TABLE-07"))
    #expect(StationCodesFormat.normalized(" k7q2 m9 ") == "CHEIN-K7Q2M9")
    #expect(StationCodesFormat.normalized("chein-k7q2m9") == "CHEIN-K7Q2M9")
    #expect(StationCodesFormat.normalized("") == "")
}

// MARK: check on site

@Test func wrongDoorNamesTheTwoToSwap() {
    let s = stations(4)
    // station 3's door has station 4's code
    let verdict = StationCodesJudge.verdict(s[3].code, at: 2, stations: s)
    #expect(verdict == .wrongDoor(found: 3, swap: (3, 4)))
    // the order of the pair never depends on which door was scanned first
    #expect(StationCodesJudge.verdict(s[0].code, at: 3, stations: s) == .wrongDoor(found: 0, swap: (1, 4)))
    #expect(StationCodesJudge.verdict(s[2].code, at: 2, stations: s) == .right)
}

@Test func foreignOldAndNotOursCodes() {
    let s = stations(4)
    #expect(StationCodesJudge.verdict("CHEIN-OTHERSESSION1", at: 0, stations: s) == .otherSession)
    #expect(StationCodesJudge.verdict("CHEIN-OLD1", at: 0, stations: s, replaced: ["CHEIN-OLD1"]) == .oldSet)
    #expect(StationCodesJudge.verdict("TABLE-07", at: 0, stations: s) == .notOurs)
    #expect(StationCodesJudge.verdict("", at: 0, stations: s) == .notOurs)
}

@Test func doneOnlyWhenEveryStationIsRight() {
    let s = stations(3)
    var check = StationCodesCheck()
    #expect(!check.allRight(s))
    check.record(.right, for: "n1", in: s)
    check.record(StationCodesJudge.verdict(s[2].code, at: 1, stations: s), for: "n2", in: s)
    #expect(check.focus == "n2")
    #expect(!check.allRight(s))
    check.clear("n2", in: s)
    #expect(check.focus == nil)
    check.record(.right, for: "n2", in: s)
    check.record(.right, for: "n3", in: s)
    #expect(check.allRight(s))
    #expect(!StationCodesCheck().allRight([]))
}

@Test func onlyHostAndDirectorsManage() {
    #expect(StationCodesRole.host.mayManage)
    #expect(StationCodesRole.admin(director: true).mayManage)
    #expect(!StationCodesRole.admin(director: false).mayManage)
    #expect(!StationCodesRole.other.mayManage)
}

// MARK: print size and a round trip through the PDF

@Test func stickerCodesAreAtLeastThirtyMillimetres() {
    // smallest symbol (version 1, 21 modules) without its quiet zone
    let symbolMM = StationCodesSize.stickers.codeMillimetres * 21 / 29
    #expect(symbolMM >= 30)
    let rect = StationCodesPDF.codeRect(slot: 11, size: .stickers)
    let page = CGRect(origin: .zero, size: StationCodesPDF.pageSize)
    #expect(page.contains(rect))
}

#if canImport(CoreImage)
private let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])

@Test(.enabled(if: detector != nil, "No QR detector on this platform"))
func codeIsDecodedFromThePDFAtPrintSize() throws {
    let s = stations(3)
    for size in StationCodesSize.allCases {
        let data = try #require(StationCodesPDF.data(stations: s, leftOut: [], size: size))
        let pdf = try #require(CGPDFDocument(CGDataProvider(data: data as CFData)!))
        #expect(pdf.numberOfPages == size.sheets(for: 3))
        let page = try #require(pdf.page(at: 1))
        // render at 150 dpi, like a phone camera at arm's length sees a printed sheet
        let scale: CGFloat = 150 / 72
        let box = page.getBoxRect(.mediaBox)
        let w = Int(box.width * scale), h = Int(box.height * scale)
        let context = try #require(CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        context.scaleBy(x: scale, y: scale)
        context.drawPDFPage(page)
        let image = try #require(context.makeImage())
        // read the first code on its own: crop its cell (top-left in PDF space = top of the bitmap)
        let r = StationCodesPDF.codeRect(slot: 0, size: size).insetBy(dx: -20, dy: -20)
        let crop = try #require(image.cropping(to: CGRect(x: r.minX * scale, y: r.minY * scale, width: r.width * scale, height: r.height * scale)))
        let found = (detector?.features(in: CIImage(cgImage: crop)) ?? []).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
        #expect(found == [s[0].code], "size \(size)")
    }
}

@Test func symbolHasQuietZoneAndLevelQSize() throws {
    let symbol = try #require(StationCodesSymbol.make("CHEIN-K7Q2M9"))
    #expect((symbol.size - 17) % 4 == 0)
    #expect(symbol.sideWithQuietZone == symbol.size + 8)
    let image = try #require(symbol.image(scale: 2))
    #expect(image.width == symbol.sideWithQuietZone * 2)
    #expect(StationCodesSymbol.make("not ours") == nil)
}
#endif

// MARK: print text (review #775)

@Test func longNameIsCutToTheCell() {
    let name = String(repeating: "外滩源老建筑群", count: 5).prefix(30)
    #expect(name.count == 30)
    let station = StationCodesStation(id: "n1", number: 1, name: String(name), code: "CHEIN-LONGNAME1")
    for size in StationCodesSize.allCases {
        let line = StationCodesPDF.nameLine(station, size: size)
        #expect(StationCodesPDF.width(of: line) <= StationCodesPDF.textWidth(size) + 0.5, "size \(size)")
    }
    // 3 mm free on each side of a sticker cell
    let cell = StationCodesPDF.cellRect(slot: 0, size: .stickers)
    #expect(abs(StationCodesPDF.textWidth(.stickers) - (cell.width - 2 * 3 * 72 / 25.4)) < 0.01)
    #expect(StationCodesPDF.data(stations: [station], leftOut: [], size: .stickers) != nil)
}

@Test func printSpeaksThePageLanguage() {
    #expect(StationCodesPDF.hint(.zh) == "打开城瘾扫一扫")
    #expect(StationCodesPDF.hint(.en) == "Scan with Chein")
    #expect(StationCodesPDF.fileName(.en) == "station-codes.pdf")
    #expect(StationCodesPDF.fileName(.zh) == "站点码.pdf")
    #expect(StationCodesPDF.data(stations: stations(2), leftOut: [], size: .four, lang: .en) != nil)
}

@Test func englishTitleCountsInSingularAndPlural() {
    #expect(StationCodesCount.english(codes: 1, sheets: 1) == "1 code, 1 sheet")
    #expect(StationCodesCount.english(codes: 4, sheets: 1) == "4 codes, 1 sheet")
    #expect(StationCodesCount.english(codes: 14, sheets: 4) == "14 codes, 4 sheets")
}

@Test func readKeyFollowsSessionAndAccount() {
    let a = StationCodesRules.readKey(sessionID: 12, account: "u1", me: "林然")
    #expect(a != StationCodesRules.readKey(sessionID: 12, account: "u2", me: "林然"))
    #expect(a != StationCodesRules.readKey(sessionID: 12, account: "", me: nil))
    #expect(a != StationCodesRules.readKey(sessionID: 13, account: "u1", me: "林然"))
    #expect(a == StationCodesRules.readKey(sessionID: 12, account: "u1", me: "林然"))
}
