import Foundation
import Testing
@testable import CheinRoute

/// QA-195: a cold-launch link opens once per process. A second shell (a frame page nested in a lane, or the root
/// rebuilt after sign-out) must not replay it over 登录.
@MainActor @Test func anOpenRequestIsConsumedOncePerProcess() {
    let request = CheinOpenRequest(page: "activity-detail", params: ["id": "1"])
    #expect(request.consume())
    #expect(!request.consume())
    let copy = request
    #expect(!copy.consume())
    #expect(CheinOpenRequest(page: "activity-detail", params: ["id": "1"]).consume())
}
