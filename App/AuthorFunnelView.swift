import CheinDesign
import SwiftUI

/// Owner topic toolbar entry for the r17-L16 §5 node funnel. Personal entry only; the server answers the author alone.
@MainActor struct AuthorFunnelToolbarLink: View {
    let topicID: Int
    let entryScope: String?
    @Environment(\.cityRetention) private var retention
    var body: some View {
        if entryScope == nil, topicID > 0, let retention, retention.isSignedIn {
            NavigationLink { AuthorFunnelView(client: retention, topicID: topicID) } label: {
                Label("authorFunnel.title", systemImage: "chart.bar.doc.horizontal")
            }
            .accessibilityIdentifier("authorFunnel.entry")
        }
    }
}

/// Per stop: reached, passed, hint used and runs that stopped after it (`GET api/author/topic/{id}/funnel`).
@MainActor struct AuthorFunnelView: View {
    let client: CityRetentionClient
    let topicID: Int
    @State private var funnel: AuthorFunnel?
    @State private var loading = true
    @State private var refusal: String?
    @State private var failed = false

    var body: some View {
        List {
            if let funnel {
                summary(funnel)
                if funnel.nodes.isEmpty {
                    Text("authorFunnel.empty").foregroundStyle(.secondary)
                } else {
                    let drop = AuthorFunnelFormatter.largestDrop(funnel)
                    Section("authorFunnel.nodes") {
                        ForEach(funnel.nodes) { node in nodeRow(node, largestDrop: drop == node.nodeID) }
                    }
                }
            } else if loading {
                ProgressView().frame(maxWidth: .infinity)
            } else if let refusal {
                Text(verbatim: refusal).foregroundStyle(.secondary).accessibilityIdentifier("authorFunnel.refused")
            } else if failed {
                Text("authorFunnel.unavailable").foregroundStyle(.secondary).accessibilityIdentifier("authorFunnel.unavailable")
            }
        }
        .cheinListSkin()
        .navigationTitle(Text("authorFunnel.title"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .accessibilityIdentifier("authorFunnel.view")
    }

    private func summary(_ funnel: AuthorFunnel) -> some View {
        Section {
            LabeledContent("authorFunnel.runs") { Text(verbatim: String(funnel.runs)).monospacedDigit() }
            LabeledContent("authorFunnel.finished") {
                Text(verbatim: [String(funnel.finished), AuthorFunnelFormatter.percent(funnel.finished, of: funnel.runs)]
                    .compactMap { $0 }.joined(separator: " · ")).monospacedDigit()
            }
        }
    }

    private func nodeRow(_ node: AuthorFunnelNode, largestDrop: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                if node.title.isEmpty { Text("authorFunnel.node \(node.order)").font(.headline) } else { Text(verbatim: node.title).font(.headline) }
                Spacer(minLength: 8)
                if let rate = AuthorFunnelFormatter.percent(node.passed, of: node.reached) {
                    Text(verbatim: rate).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                }
                if largestDrop {
                    Image(systemName: "arrow.down.right.circle.fill").foregroundStyle(.orange)
                        .accessibilityLabel(Text("authorFunnel.largestDrop"))
                }
            }
            ProgressView(value: Double(min(node.passed, node.reached)), total: Double(max(node.reached, 1)))
                .accessibilityHidden(true)
            HStack(spacing: 0) {
                metric("authorFunnel.reached", node.reached)
                metric("authorFunnel.passed", node.passed)
                metric("authorFunnel.hintUsed", node.hintUsed)
                metric("authorFunnel.dropAfter", node.dropAfter)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("authorFunnel.node.\(node.nodeID)")
    }

    private func metric(_ title: LocalizedStringKey, _ value: Int) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: String(value)).font(.subheadline.weight(.semibold)).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            funnel = try await client.funnel(topicID: topicID)
            refusal = nil; failed = false
        } catch is CancellationError {
            return
        } catch {
            refusal = (error as? CityRetentionFailure)?.serverMessage
            failed = refusal == nil
        }
    }
}
