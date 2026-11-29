import SwiftUI

@MainActor struct NativeHomeReturnRunSection: View {
    let model: NativeHomeReturnSelectionCoordinator
    let home: PrivateHomeSnapshot?
    var body: some View {
        if model.isAuthorized {
            Section {
                Text("homeReturn.runBoundary", tableName: "NativeHomeReturn").cyText(.bodyCompact)
                if model.phase == .loading {
                    CYSkeleton(variant: .row, labelText: Text("homeReturn.phase.loading", tableName: "NativeHomeReturn"))
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("homeReturn.loading")
                }
                if model.phase == .unavailable || model.phase == .blocked {
                    CYSectionFailure {
                        Text(LocalizedStringKey(model.phase == .blocked ? "homeReturn.failure.storageUnavailable" : "homeReturn.unavailable"), tableName: "NativeHomeReturn")
                    } actions: {
                        Button("action.retry") { Task { await model.load() } }
                            .disabled(model.selected?.isBusy == true)
                            .accessibilityIdentifier("homeReturn.retry")
                    }
                }
                if model.phase == .ready, model.runs.isEmpty, !model.truncated, model.selected == nil {
                    Text("homeReturn.noRuns", tableName: "NativeHomeReturn")
                }
                if model.truncated { Text("homeReturn.runsTruncated", tableName: "NativeHomeReturn").cyText(.bodyCompact) }
                if model.truncated {
                    Button { Task { await model.loadMore() } } label: { Text("homeReturn.loadMoreRuns", tableName: "NativeHomeReturn") }
                        .disabled(!model.canSelect).accessibilityIdentifier("homeReturn.loadMoreRuns")
                }
                if model.loadingMore {
                    CYSkeleton(variant: .row, labelText: Text("homeReturn.phase.loading", tableName: "NativeHomeReturn"))
                        .listRowBackground(Color.clear)
                }
                if model.paginationUnavailable { Text("homeReturn.moreUnavailable", tableName: "NativeHomeReturn").cyText(.bodyCompact) }
                ForEach(model.runs) { run in
                    Button { Task { await model.select(run) } } label: {
                        VStack(alignment: .leading) {
                            Text("homeReturn.selectRun", tableName: "NativeHomeReturn") + Text(verbatim: " #\(run.runId)")
                            (Text("homeReturn.sourceActivity", tableName: "NativeHomeReturn") + Text(verbatim: " #\(run.activityId) · ") +
                             Text("homeReturn.sourceTopic", tableName: "NativeHomeReturn") + Text(verbatim: " #\(run.topicId)")).cyText(.meta)
                        }
                    }.disabled(!model.canSelect).accessibilityIdentifier("homeReturn.run.\(run.runId)")
                }
                if model.phase != .unavailable && model.phase != .blocked {
                    Button { Task { await model.load() } } label: { Text("homeReturn.refreshRuns", tableName: "NativeHomeReturn") }
                        .disabled(model.phase == .loading || model.selected?.isBusy == true)
                        .accessibilityIdentifier("homeReturn.refreshRuns")
                }
            } header: { Text("homeReturn.selectRun", tableName: "NativeHomeReturn") }
            if let selected = model.selected, model.phase == .ready {
                NativeHomeReturnSection(model: selected, home: home).id(ObjectIdentifier(selected))
            }
        } else {
            Section { Text("homeReturn.phase.invalidated", tableName: "NativeHomeReturn") }
        }
    }
    // The parent Form's task loads read-only selection; no GPS or restore is automatic.
}

private struct NativeHomeReturnSelectionKey: EnvironmentKey { static let defaultValue: NativeHomeReturnSelectionCoordinator? = nil }
extension EnvironmentValues {
    var nativeHomeReturnSelection: NativeHomeReturnSelectionCoordinator? {
        get { self[NativeHomeReturnSelectionKey.self] }
        set { self[NativeHomeReturnSelectionKey.self] = newValue }
    }
}
