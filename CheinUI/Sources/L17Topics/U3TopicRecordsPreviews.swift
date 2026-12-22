import SwiftUI
import CheinDesign
import CheinRoute

// u3 · topic-records / topic-record previews: one per review state, plus AX5 and English.
#if DEBUG
private struct U3TopicRecordsPreviewHost: View {
    let page: String
    let state: String
    var params: [String: String] = [:]
    @State private var session: L17Session

    init(page: String, state: String, params: [String: String] = [:]) {
        self.page = page
        self.state = state
        self.params = params
        _session = State(initialValue: L17Session(pageState: state, params: params))
    }

    var body: some View {
        CheinNavigationRoot {
            if page == "topic-record" {
                U3TopicRecordsRecordView(session: $session)
            } else {
                U3TopicRecordsView(session: $session)
            }
        }
        .preferredColorScheme(.dark)
    }
}

#Preview("topic-records · normal") { U3TopicRecordsPreviewHost(page: "topic-records", state: "normal") }
#Preview("topic-records · many") { U3TopicRecordsPreviewHost(page: "topic-records", state: "many") }
#Preview("topic-records · only-unfinished") { U3TopicRecordsPreviewHost(page: "topic-records", state: "only-unfinished") }
#Preview("topic-records · empty") { U3TopicRecordsPreviewHost(page: "topic-records", state: "empty") }
#Preview("topic-records · loading") { U3TopicRecordsPreviewHost(page: "topic-records", state: "loading") }
#Preview("topic-records · error") { U3TopicRecordsPreviewHost(page: "topic-records", state: "error") }
#Preview("topic-records · more-error") { U3TopicRecordsPreviewHost(page: "topic-records", state: "more-error") }
#Preview("topic-records · signed-out") { U3TopicRecordsPreviewHost(page: "topic-records", state: "signed-out") }
#Preview("topic-records · offline") { U3TopicRecordsPreviewHost(page: "topic-records", state: "offline") }
#Preview("topic-records · theme t1") { U3TopicRecordsPreviewHost(page: "topic-records", state: "normal", params: ["id": "t1"]) }
#Preview("topic-records · AX5") {
    U3TopicRecordsPreviewHost(page: "topic-records", state: "normal").environment(\.dynamicTypeSize, .accessibility5)
}
#Preview("topic-records · English") {
    U3TopicRecordsPreviewHost(page: "topic-records", state: "normal").environment(\.cheinLang, .en)
}

#Preview("topic-record · normal") { U3TopicRecordsPreviewHost(page: "topic-record", state: "normal", params: ["session": "1042"]) }
#Preview("topic-record · full") { U3TopicRecordsPreviewHost(page: "topic-record", state: "full", params: ["session": "1042"]) }
#Preview("topic-record · untitled") { U3TopicRecordsPreviewHost(page: "topic-record", state: "untitled", params: ["session": "1030"]) }
#Preview("topic-record · loading") { U3TopicRecordsPreviewHost(page: "topic-record", state: "loading", params: ["session": "1042"]) }
#Preview("topic-record · error") { U3TopicRecordsPreviewHost(page: "topic-record", state: "error", params: ["session": "1042"]) }
#Preview("topic-record · replaying") { U3TopicRecordsPreviewHost(page: "topic-record", state: "replaying", params: ["session": "1042"]) }
#Preview("topic-record · replay-failed") { U3TopicRecordsPreviewHost(page: "topic-record", state: "replay-failed", params: ["session": "1042"]) }
#Preview("topic-record · AX5") {
    U3TopicRecordsPreviewHost(page: "topic-record", state: "full", params: ["session": "1042"]).environment(\.dynamicTypeSize, .accessibility5)
}
#endif
