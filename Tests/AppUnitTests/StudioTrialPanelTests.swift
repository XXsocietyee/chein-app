#if DEBUG
import XCTest
@testable import Questify

final class StudioTrialPanelTests: XCTestCase {
    private let submissionId = UUID()
    private let digest = String(repeating: "a", count: 64)

    private var info: StudioReleaseInfo {
        release()
    }

    private func release(
        id: UUID? = nil,
        digest: String? = nil
    ) -> StudioReleaseInfo {
        StudioReleaseInfo(
            submissionId: id ?? submissionId,
            digest: digest ?? self.digest,
            revision: 1,
            listed: true,
            runs: 10,
            completed: 8
        )
    }

    private func scope(
        session: AnyObject? = nil,
        accountID: Int = 7,
        revision: UInt64 = 1,
        id: UUID? = nil,
        digest: String? = nil
    ) -> StudioTrialPanelScope {
        StudioTrialPanelScope(
            sessionID: ObjectIdentifier(session ?? self),
            accountID: accountID,
            apiRevision: revision,
            submissionId: id ?? submissionId,
            digest: digest ?? self.digest
        )
    }

    private func assessment(
        status: String = "PASS",
        reasons: [String] = [],
        reviews: [Double] = [95, 99.25],
        surveys: [Double] = [98.75, 100]
    ) -> [String: Any] {
        // The backend emits decimals. Darwin JSONSerialization emits Double(99.99) as 99.989999999999995.
        func decimal(_ value: Double) -> NSDecimalNumber {
            NSDecimalNumber(string: String(value), locale: Locale(identifier: "en_US_POSIX"))
        }
        return [
            "status": status,
            "reasons": reasons,
            "reviews": reviews.map(decimal),
            "surveys": surveys.map(decimal)
        ]
    }

    private func decode(
        _ stage: String = "SEALED",
        assessment: Any? = nil,
        id: UUID? = nil,
        digest: String? = nil
    ) throws -> StudioTrialSummary {
        var object: [String: Any] = [
            "submissionId": (id ?? submissionId).uuidString,
            "digest": digest ?? self.digest,
            "stage": stage
        ]
        object["assessment"] = assessment

        let data = try JSONSerialization.data(withJSONObject: object)
        return try JSONDecoder().decode(StudioTrialSummary.self, from: data)
    }

    func testUnsealedStagesAcceptOnlyMissingOrNullAssessment() throws {
        for stage in ["NONE", "COLLECTING"] {
            XCTAssertTrue(try decode(stage).matches(info))
            XCTAssertTrue(
                try decode(stage, assessment: NSNull()).matches(info)
            )
            XCTAssertFalse(
                try decode(stage, assessment: assessment()).matches(info)
            )
        }

        XCTAssertFalse(try decode("SEALED").matches(info))
        XCTAssertFalse(
            try decode("SEALED", assessment: NSNull()).matches(info)
        )
        XCTAssertFalse(try decode("UNKNOWN").matches(info))
        XCTAssertFalse(
            try decode("sealed", assessment: assessment()).matches(info)
        )
    }

    func testSubmissionAndDigestMustMatchValidRelease() throws {
        let item = try decode(assessment: assessment())
        let otherDigest = String(repeating: "b", count: 64)

        XCTAssertTrue(info.valid)
        XCTAssertTrue(item.matches(info))
        XCTAssertFalse(item.matches(release(id: UUID())))
        XCTAssertFalse(item.matches(release(digest: otherDigest)))
        XCTAssertFalse(try decode("NONE", id: UUID()).matches(info))
        XCTAssertFalse(
            try decode("COLLECTING", digest: otherDigest).matches(info)
        )

        let invalid = release(digest: "")
        XCTAssertFalse(invalid.valid)
        XCTAssertFalse(try decode("NONE", digest: "").matches(invalid))
    }

    func testPassPreservesReviewAndSurveyOrder() throws {
        let item = try decode(assessment: assessment())
        let result = try XCTUnwrap(item.assessment)

        XCTAssertTrue(item.matches(info))
        XCTAssertEqual(result.status, "PASS")
        XCTAssertEqual(result.reviews, [95, Decimal(9925) / 100])
        XCTAssertEqual(result.surveys, [Decimal(9875) / 100, 100])
        XCTAssertTrue(result.reasons.isEmpty)

        let threshold = assessment(
            reviews: [95, 95],
            surveys: [95, 95]
        )
        XCTAssertTrue(try decode(assessment: threshold).matches(info))
    }

    func testPassRejectsAnyScoreBelowThreshold() throws {
        for index in 0..<4 {
            var scores = [95.0, 95.0, 95.0, 95.0]
            scores[index] = 94.99

            let value = assessment(
                reviews: Array(scores.prefix(2)),
                surveys: Array(scores.suffix(2))
            )

            XCTAssertFalse(
                try decode(assessment: value).matches(info),
                "第 \(index + 1) 项低于通过线"
            )
        }
    }

    func testAssessmentRequiresExactlyTwoValuesPerGroup() throws {
        for scores: [Double] in [[], [95], [95, 96, 97]] {
            XCTAssertFalse(
                try decode(
                    assessment: assessment(reviews: scores)
                ).matches(info)
            )
            XCTAssertFalse(
                try decode(
                    assessment: assessment(surveys: scores)
                ).matches(info)
            )
        }
    }

    func testFailStillRequiresValidRangeAndPrecision() throws {
        let reasons = ["FAILED_REVIEW_SCORE"]
        let boundary = assessment(
            status: "FAIL",
            reasons: reasons,
            reviews: [0, 100],
            surveys: [0.01, 99.99]
        )
        XCTAssertTrue(try decode(assessment: boundary).matches(info))

        for score in [-0.01, 100.01, 94.995, 95.001, 0.001, 99.999] {
            for index in 0..<4 {
                var scores = [95.0, 95.0, 95.0, 95.0]
                scores[index] = score

                let value = assessment(
                    status: "FAIL",
                    reasons: reasons,
                    reviews: Array(scores.prefix(2)),
                    surveys: Array(scores.suffix(2))
                )

                XCTAssertFalse(
                    try decode(assessment: value).matches(info),
                    "不应接受得分 \(score)"
                )
            }
        }

        let nonNumeric = StudioTrialSummary(
            submissionId: submissionId,
            digest: digest,
            stage: "SEALED",
            assessment: StudioTrialPanelAssessment(
                status: "FAIL",
                reasons: reasons,
                reviews: [.nan, 95],
                surveys: [95, 95]
            )
        )
        XCTAssertFalse(nonNumeric.matches(info))
    }

    func testStatusAndReasonRules() throws {
        let invalid = [
            assessment(status: "PENDING"),
            assessment(status: "pass"),
            assessment(reasons: ["FAILED_BLOCKERS"]),
            assessment(status: "FAIL"),
            assessment(status: "FAIL", reasons: [""]),
            assessment(status: "FAIL", reasons: ["BLOCKERS"]),
            assessment(status: "FAIL", reasons: ["FAILED_UNKNOWN"]),
            assessment(
                status: "FAIL",
                reasons: ["FAILED_PLACE", "服务端未知文案"]
            )
        ]

        for value in invalid {
            XCTAssertFalse(try decode(assessment: value).matches(info))
        }
    }

    func testKnownFailureReasonsHaveLocalChineseLabels() throws {
        let reasons = [
            "FAILED_BLOCKERS",
            "FAILED_KEY_DIMENSION",
            "FAILED_REVIEW_SCORE",
            "FAILED_INSTRUMENT_SCORE",
            "FAILED_COMPLETION",
            "FAILED_PLACE",
            "FAILED_PARTNER",
            "FAILED_NEXT_DAY"
        ]

        for reason in reasons {
            let value = assessment(status: "FAIL", reasons: [reason])
            let item = try decode(assessment: value)
            XCTAssertTrue(item.matches(info), reason)

            let labels = try XCTUnwrap(item.assessment).reasonTexts
            XCTAssertEqual(labels.count, 1)
            XCTAssertFalse(labels[0].isEmpty)
            XCTAssertFalse(labels[0].contains("FAILED_"))
        }

        let combined = assessment(status: "FAIL", reasons: reasons)
        let item = try decode(assessment: combined)
        XCTAssertTrue(item.matches(info))
        let labels = try XCTUnwrap(item.assessment).reasonTexts
        XCTAssertEqual(Set(labels).count, reasons.count)

        let unknown = assessment(
            status: "FAIL",
            reasons: ["服务端未知文案"]
        )
        let rejected = try decode(assessment: unknown)
        XCTAssertFalse(rejected.matches(info))
        XCTAssertEqual(rejected.assessment?.reasonTexts, [])
    }

    func testMalformedAssessmentFailsDecoding() throws {
        for field in ["status", "reasons", "reviews", "surveys"] {
            var value = assessment()
            value.removeValue(forKey: field)
            XCTAssertThrowsError(try decode(assessment: value))
        }

        var wrongType = assessment()
        wrongType["reviews"] = ["95", "100"]
        XCTAssertThrowsError(try decode(assessment: wrongType))

        wrongType = assessment()
        wrongType["surveys"] = [95, NSNull()] as [Any]
        XCTAssertThrowsError(try decode(assessment: wrongType))
    }

    func testDuplicateRequestsAreSuppressedAndRefreshClearsData() throws {
        var state = StudioTrialPanelState()
        let key = scope()
        let item = try decode(assessment: assessment())

        XCTAssertEqual(state.phase, .idle)
        state.refresh()
        XCTAssertNil(state.requestID)

        state.select(key)
        let first = try XCTUnwrap(state.requestID)
        state.select(key)
        state.refresh()
        XCTAssertEqual(state.requestID, first)

        state.finish(first, current: key, info: info, item: item)
        XCTAssertEqual(state.phase, .loaded(item))
        XCTAssertNil(state.requestID)

        state.select(key)
        XCTAssertEqual(state.phase, .loaded(item))

        state.refresh()
        let second = try XCTUnwrap(state.requestID)
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(state.phase, .loading(second))

        state.finish(first, current: key, info: info, item: item)
        XCTAssertEqual(state.phase, .loading(second))

        state.finish(second, current: key, info: info, item: item)
        XCTAssertEqual(state.phase, .loaded(item))
    }

    func testFailureAndInvalidResponseCanBeRetried() throws {
        var state = StudioTrialPanelState()
        let key = scope()
        state.select(key)

        let first = try XCTUnwrap(state.requestID)
        state.finish(first, current: key, info: info, item: nil)
        XCTAssertEqual(state.phase, .failed)

        state.refresh()
        let second = try XCTUnwrap(state.requestID)
        let invalid = try decode("NONE", id: UUID())
        state.finish(second, current: key, info: info, item: invalid)
        XCTAssertEqual(state.phase, .failed)

        state.refresh()
        let third = try XCTUnwrap(state.requestID)
        let item = try decode("COLLECTING")
        state.finish(third, current: key, info: info, item: item)
        XCTAssertEqual(state.phase, .loaded(item))
    }

    func testScopeChangesClearDataAndRejectOldResponses() throws {
        let original = scope()
        let otherSession = NSObject()
        let item = try decode(assessment: assessment())
        let alternatives: [StudioTrialPanelScope?] = [
            nil,
            scope(session: otherSession),
            scope(accountID: 8),
            scope(revision: 2),
            scope(id: UUID()),
            scope(digest: String(repeating: "b", count: 64))
        ]

        for next in alternatives {
            var state = StudioTrialPanelState()
            state.select(original)
            let first = try XCTUnwrap(state.requestID)
            state.finish(first, current: original, info: info, item: item)
            XCTAssertEqual(state.phase, .loaded(item))

            state.select(next)
            XCTAssertEqual(state.scope, next)

            if next == nil {
                XCTAssertEqual(state.phase, .idle)
            } else {
                let pending = try XCTUnwrap(state.requestID)
                XCTAssertEqual(state.phase, .loading(pending))
            }

            state.select(original)
            let old = try XCTUnwrap(state.requestID)
            state.select(next)
            let expected = state.phase

            state.finish(old, current: next, info: info, item: item)
            XCTAssertEqual(state.phase, expected)
        }
    }

    func testLiveScopeIsRecheckedBeforeAcceptingResponse() throws {
        let original = scope()
        let item = try decode(assessment: assessment())

        for current: StudioTrialPanelScope? in [
            nil, scope(accountID: 8), scope(revision: 2)
        ] {
            var state = StudioTrialPanelState()
            state.select(original)
            let request = try XCTUnwrap(state.requestID)

            state.finish(
                request,
                current: current,
                info: info,
                item: item
            )

            XCTAssertNil(state.scope)
            XCTAssertEqual(state.phase, .idle)
        }
    }

    func testLeavingAndReturningCannotRestoreCancelledResponse() throws {
        var state = StudioTrialPanelState()
        let key = scope()
        let item = try decode(assessment: assessment())

        state.select(key)
        let previous = try XCTUnwrap(state.requestID)
        state.select(nil)
        XCTAssertEqual(state.phase, .idle)

        state.select(key)
        let active = try XCTUnwrap(state.requestID)
        XCTAssertNotEqual(previous, active)

        state.finish(previous, current: key, info: info, item: item)
        XCTAssertEqual(state.phase, .loading(active))

        state.finish(active, current: key, info: info, item: item)
        XCTAssertEqual(state.phase, .loaded(item))

        state.select(nil)
        XCTAssertEqual(state.phase, .idle)
        XCTAssertNil(state.scope)
    }
}
#endif
