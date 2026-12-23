import SRSamples
import XCTest
@testable import SRCore

final class ContractTests: XCTestCase {
    func testEverySampleDecodes() {
        XCTAssertFalse(Samples.all.isEmpty)
        XCTAssertEqual(Samples.all["没开掷骰"], .off)
        XCTAssertEqual(Samples.run("还没掷开局").phase, .start)
        XCTAssertEqual(Samples.run("开局赢，等分点").suggest, RunStats(hp: 4, sta: 6, luck: 4))
        XCTAssertEqual(Samples.run("路上可以掷").rollable, .mid)
        XCTAssertEqual(Samples.run("没体力了").zero, [.sta])
        XCTAssertEqual(Samples.run("重掷翻盘").mid?.first?.n, 7)
        XCTAssertNotNil(Samples.run("支线做完").side?.question)
        XCTAssertEqual(Samples.run("圆满").ending?.version, .whole)
        XCTAssertEqual(Samples.run("连线错了一对").judges["2"]?.badIds, ["b", "3"])
    }
    func testSamplesCanBeAnyPet() {
        for pet in Pet.allCases {
            let run = Samples.run("支线做完", pet: pet)
            XCTAssertEqual(run.pet, pet)
            XCTAssertTrue(run.side!.gift!.contains(pet.name), pet.name)
        }
    }
    func testChoiceStyleFollowsTheLook() {
        XCTAssertEqual(Look.allCases.filter { $0.choiceStyle == .dot }, [.stardust, .survival])
    }
    func testSharedCasesArePresent() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "dice-run-cases", withExtension: "json"))
        XCTAssertNotNil(try JSONSerialization.jsonObject(with: Data(contentsOf: url)))
    }
}
