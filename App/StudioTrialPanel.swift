#if DEBUG
import Foundation
import SwiftUI
import CheinDesign

struct StudioTrialSummary: Decodable, Equatable {
    let submissionId: UUID
    let digest: String
    let stage: String
    let assessment: StudioTrialPanelAssessment?

    func matches(_ info: StudioReleaseInfo) -> Bool {
        guard info.valid,
              submissionId == info.submissionId,
              digest == info.digest else {
            return false
        }

        switch stage {
        case "NONE", "COLLECTING":
            return assessment == nil
        case "SEALED":
            return assessment?.valid == true
        default:
            return false
        }
    }
}

struct StudioTrialPanelAssessment: Decodable, Equatable {
    let status: String
    let reasons: [String]
    let reviews: [Decimal]
    let surveys: [Decimal]

    private static let reasonLabels: [String: String] = [
        "FAILED_BLOCKERS": "存在阻断性问题",
        "FAILED_KEY_DIMENSION": "关键维度未达标",
        "FAILED_REVIEW_SCORE": "独立评审得分未达标",
        "FAILED_INSTRUMENT_SCORE": "问卷得分未达标",
        "FAILED_COMPLETION": "完成情况未达标",
        "FAILED_PLACE": "实地场所要求未满足",
        "FAILED_PARTNER": "伙伴相关要求未满足",
        "FAILED_NEXT_DAY": "次日跟进要求未满足"
    ]

    var reasonTexts: [String] {
        reasons.compactMap { Self.reasonLabels[$0] }
    }

    fileprivate var valid: Bool {
        guard reviews.count == 2, surveys.count == 2 else {
            return false
        }

        let scores = reviews + surveys
        guard scores.allSatisfy(Self.validScore) else {
            return false
        }

        switch status {
        case "PASS":
            return reasons.isEmpty && scores.allSatisfy { $0 >= 95 }
        case "FAIL":
            return !reasons.isEmpty
                && reasons.allSatisfy { Self.reasonLabels[$0] != nil }
        default:
            return false
        }
    }

    private static func validScore(_ value: Decimal) -> Bool {
        guard !value.isNaN, value >= 0, value <= 100 else {
            return false
        }

        var original = value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &original, 2, .plain)
        return rounded == value
    }
}

struct StudioTrialPanelScope: Equatable {
    let sessionID: ObjectIdentifier
    let accountID: Int
    let apiRevision: UInt64
    let submissionId: UUID
    let digest: String
}

enum StudioTrialPanelPhase: Equatable {
    case idle
    case loading(UUID)
    case loaded(StudioTrialSummary)
    case failed
}

struct StudioTrialPanelState {
    private(set) var scope: StudioTrialPanelScope?
    private(set) var phase: StudioTrialPanelPhase = .idle

    var requestID: UUID? {
        guard case let .loading(id) = phase else { return nil }
        return id
    }

    mutating func select(_ next: StudioTrialPanelScope?) {
        guard next != scope else { return }
        scope = next
        phase = next == nil ? .idle : .loading(UUID())
    }

    mutating func refresh() {
        guard scope != nil, requestID == nil else { return }
        phase = .loading(UUID())
    }

    mutating func finish(
        _ id: UUID,
        current: StudioTrialPanelScope?,
        info: StudioReleaseInfo,
        item: StudioTrialSummary?
    ) {
        guard requestID == id else { return }

        guard let current, current == scope,
              current.submissionId == info.submissionId,
              current.digest == info.digest else {
            select(nil)
            return
        }

        guard let item, item.matches(info) else {
            phase = .failed
            return
        }

        phase = .loaded(item)
    }
}

@MainActor
struct StudioTrialPanel: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let info: StudioReleaseInfo

    @Environment(\.scenePhase) private var scenePhase
    @State private var state = StudioTrialPanelState()

    private var currentScope: StudioTrialPanelScope? {
        guard scenePhase == .active,
              session === api.session,
              let accountID = session.account?.id,
              api.current,
              info.valid else {
            return nil
        }

        return StudioTrialPanelScope(
            sessionID: ObjectIdentifier(session),
            accountID: accountID,
            apiRevision: api.revision,
            submissionId: info.submissionId,
            digest: info.digest
        )
    }

    var body: some View {
        let scope = currentScope
        let requestID = state.requestID

        List {
            Section {
                Text("功能测试 · 待 UI 设计")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)

                Text("本页仅展示审核汇总，未核验原始实地证据。结果仅适用于本项目的测试约定，不能作为第三方认证或普遍质量的证明。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let scope {
                if state.scope == scope {
                    switch state.phase {
                    case .idle, .loading:
                        loadingSection
                    case .failed:
                        Section {
                            Text("无法读取或核对审核汇总，请重试。")
                            Button("重试") {
                                refresh(scope)
                            }
                        }
                    case let .loaded(item):
                        report(item)

                        Section {
                            Button("刷新审核汇总") {
                                refresh(scope)
                            }
                        }
                    }
                } else {
                    loadingSection
                }
            } else {
                Section {
                    Text(unavailableMessage)
                        .foregroundStyle(.secondary)
                }
            }
        }.cheinListSkin()
        .navigationTitle("TEST 证据审核汇总")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            state.select(currentScope)
        }
        .onChange(of: scope) { _, next in
            state.select(next)
        }
        .onDisappear {
            state.select(nil)
        }
        .task(id: requestID) {
            guard let requestID, let scope else { return }
            await load(requestID, scope: scope)
        }
    }

    private var unavailableMessage: String {
        if scenePhase != .active {
            return "回到应用后可查看审核汇总。"
        }
        if session.account?.id == nil {
            return "请先登录后再查看审核汇总。"
        }
        if !info.valid {
            return "作品版本信息无效，请返回后重新选择作品。"
        }
        return "当前会话已变更，请返回后重新进入。"
    }

    private var loadingSection: some View {
        Section {
            Text("正在读取审核汇总…")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func report(_ item: StudioTrialSummary) -> some View {
        if let assessment = item.assessment {
            Section("审核结果") {
                LabeledContent("证据状态", value: "已封存")
                LabeledContent(
                    "审核结论",
                    value: assessment.status == "PASS" ? "通过" : "未通过"
                )

                if assessment.status == "FAIL" {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("未通过原因")
                            .font(.headline)
                        Text(assessment.reasonTexts.joined(separator: "\n"))
                    }
                }
            }

            Section("独立评审 · 百分制") {
                score("评审一", assessment.reviews[0])
                score("评审二", assessment.reviews[1])
            }

            Section("问卷得分 · 百分制") {
                score("PXI", assessment.surveys[0])
                score("GUESS-18", assessment.surveys[1])
            }

            Section {
                Text("按本项目约定，四项得分均须达到 95 分，并满足其他审核要求，方可通过。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } else {
            Section("证据状态") {
                if item.stage == "COLLECTING" {
                    Text("正在收集证据，封存后可查看审核结果。")
                } else {
                    Text("尚未开始收集测试证据。")
                }
            }
        }
    }

    private func score(_ title: String, _ value: Decimal) -> some View {
        let number = value.formatted(
            .number.precision(.fractionLength(0...2))
        )
        return LabeledContent(title, value: number + " 分")
    }

    private func refresh(_ scope: StudioTrialPanelScope) {
        guard currentScope == scope, state.scope == scope else { return }
        state.refresh()
    }

    private func load(
        _ requestID: UUID,
        scope: StudioTrialPanelScope
    ) async {
        guard !Task.isCancelled,
              state.requestID == requestID,
              state.scope == scope else {
            return
        }

        guard currentScope == scope else {
            state.select(nil)
            return
        }

        let result: StudioTrialSummary?
        do {
            let item: StudioTrialSummary = try await api.directory(
                .trial(info.submissionId)
            )
            result = item
        } catch {
            result = nil
        }

        guard !Task.isCancelled else { return }

        state.finish(
            requestID,
            current: currentScope,
            info: info,
            item: result
        )
    }
}
#endif
