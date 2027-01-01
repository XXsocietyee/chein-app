import SRCore
import SRSamples
import XCTest

final class StoryCapturePlanTests: XCTestCase {
    private var plans: [StoryCapturePlan] {
        Look.allCases.flatMap { look in
            (StoryCapturePlan.main(look) + StoryCapturePlan.details).map { StoryCapturePlan(look: look, id: $0) }
        }
    }

    func testEveryAttachmentHasAnIndependentRun() throws {
        let url = try XCTUnwrap(Samples.resourceURL)
        let samples = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(Set(plans.map { $0.look.rawValue + "-" + $0.id }).count, 76)
        for plan in plans {
            let expected: RunPhase = plan.id == "dice-ready" ? .start
                : ["passport", "ending-tail", "story-whole-end"].contains(plan.id) ? .done : .play
            XCTAssertEqual(try plan.run(from: samples)?.phase, expected, plan.id)
        }
        var broken = samples
        broken["圆满"] = ["enabled": "bad"]
        XCTAssertEqual(plans.compactMap { try? $0.run(from: broken) }.count, 64)
    }

    func testMissingPicturesOnlyAffectTheirConsumers() {
        let photos = ["fe-night.jpg", "midlife-day.jpg", "city-camera.jpg"]
        XCTAssertEqual(Set(plans.flatMap(\.pictures)), Set(photos))
        for file in photos {
            let failed = plans.filter { $0.pictures.contains(file) }
            XCTAssertEqual(failed.count, file == photos[0] ? 16 : 4)
            XCTAssertEqual(Set(failed.map(\.id)), file == photos[0]
                ? ["story-open", "plain-story", "pickup", "q-image"] : ["q-image"])
        }
        XCTAssertTrue(plans.filter { $0.id == "q-image" }.allSatisfy { $0.pictures == photos })
    }

    func testQuestionMountAndShaderRequirements() {
        XCTAssertEqual(plans.filter(\.needsQuestion).count, 28)
        XCTAssertEqual(Set(plans.flatMap(\.shaders)).count, 26)
        XCTAssertTrue(plans.filter { $0.id == "q-story" }.allSatisfy { !$0.needsQuestion })
        for plan in plans where plan.id == "plain-choice" {
            XCTAssertEqual(plan.shaders.isEmpty, plan.look.choiceStyle == .dot)
        }
    }
}
