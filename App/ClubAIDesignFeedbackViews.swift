import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@MainActor final class ClubAIDesignFeedbackModel: ObservableObject {
    @Published private(set) var revision = 0
    private(set) var state = ClubAIDesignFeedbackState()
    func bind(_ context: ClubAIDesignFeedbackContext) { state.bind(context) }
    func appear() { state.appear(); revision += 1 }
    func leave() { state.leave(); revision += 1 }
    func copy(_ permit: ClubAIDesignFeedbackState.Permit,
              current: () -> ClubAIDesignFeedbackContext?,
              generating: () -> Bool,
              write: (String) -> Bool) {
        guard let before = current(), let attempt = state.beginCopy(permit, current: before, generating: generating()) else { return }
        revision += 1
        let succeeded = write(attempt.text)
        state.completeCopy(attempt, succeeded: succeeded, current: current(), generating: generating())
        revision += 1
    }
    static func writeClipboard(_ text: String) -> Bool {
        #if canImport(UIKit)
        let board = UIPasteboard.general
        let before = board.changeCount
        // changeCount is not pasteboard content. hasStrings would be a content probe.
        LocalPasteboard.copy(text, to: board)
        return board.changeCount != before
        #else
        return false
        #endif
    }
}

@MainActor enum ClubAIDesignPromoSnapshot {
    static func current(clubID: Int, session: PublishingSession?, operationID: UUID,
                        generating: Bool, flow: ClubAIDesignFlow,
                        expectedGeneration: Int, expectedCopy: String) -> ClubAIDesignFeedbackContext? {
        // result asks the flow's live identity provider; a cached session alone is insufficient.
        guard !generating, !flow.busy, let result = flow.result,
              flow.resultGeneration == expectedGeneration,
              result.promoCopy.utf8.elementsEqual(expectedCopy.utf8), !expectedCopy.isEmpty else { return nil }
        return .init(clubID: clubID, session: session, operationID: operationID,
                     resultGeneration: expectedGeneration, promoCopy: expectedCopy)
    }
}

