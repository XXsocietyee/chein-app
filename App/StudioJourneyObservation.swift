#if DEBUG
import SwiftUI

/// An optional per-action report. No answer, author text, time, device ID or analytics ID.
struct StudioJourneyObservation: Codable, Equatable {
    enum Kind: String, Codable { case first = "HINT_1", second = "HINT_2", exit = "EXIT" }
    let teamId: Int
    let roomId: UUID
    let revision: Int
    let scene: Int
    let kind: Kind
    let consent: Bool

    struct Receipt: Decodable {
        let roomId: UUID
        let revision: Int
        let scene: Int
        let kind: Kind

        func matches(_ input: StudioJourneyObservation) -> Bool {
            input.consent && roomId == input.roomId && revision == input.revision &&
                scene == input.scene && kind == input.kind
        }
    }

    func request(baseURL: URL, token: String) throws -> URLRequest {
        guard consent, teamId > 0, (0...Int(Int32.max)).contains(revision), (1...128).contains(scene),
              baseURL.scheme == "https", AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        let url = baseURL.appendingPathComponent("api/studio/releases/observation")
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        request.httpBody = try encoder.encode(self)
        return request
    }

    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard !request.httpShouldHandleCookies, request.httpBodyStream == nil,
              let token = request.value(forHTTPHeaderField: "Authorization"),
              let body = request.httpBody, body.count <= 512,
              let input = try? JSONDecoder().decode(Self.self, from: body),
              let expected = try? input.request(baseURL: baseURL, token: token) else { return false }
        return request.url?.absoluteString == expected.url?.absoluteString &&
            request.httpMethod == expected.httpMethod && request.httpBody == expected.httpBody &&
            request.allHTTPHeaderFields == expected.allHTTPHeaderFields
    }
}

/// Only guidance about mechanics, never hidden scene fields or another player's clue.
enum StudioJourneyHelp {
    static func lines(_ game: StudioStory.Game, field: String?) -> (String, String) {
        switch game {
        case .order: ("先找出题面中的时间或因果关系。", "先定开头和结尾，再逐个填中间项。可以重新排序。")
        case .partners: ("只看自己收到的线索。", "请另一位队友核对自己的条件，找出两边都符合的选项。")
        case .fork: ("不同选择会改变后续场景。", "看哪种调查方式更适合现在的时间和环境，再与队友确认。")
        case .find: ("先从题面找出目标特征。", "按行排除不符合条件的卡片，再点选目标。")
        case .scratch: ("留意遮盖区域。", "擦开遮盖层，读出线索后继续。")
        case .shake: ("可以不用摇动手机。", "连续点按按钮完成提示的次数。")
        case .field where field == "site": ("找出需要对照的观察对象。", "不方便到现场时，切换到查档，重新比对证据中的关系。")
        case .field: ("先读清本场的互动要求。", "把题面中的动作和可操作的控件对应起来。")
        case .kit: ("先辨认目标，再看操作限制。", "把任务分成几步，每一步只改变一个条件。")
        case .quiz: ("把问题里的条件逐个列出来。", "排除与任一条件冲突的选项，再回看剩下的选项。")
        }
    }
}

@MainActor struct StudioJourneyActions: View {
    let api: StudioRemoteAPI
    let team: Int
    let room: StudioChannelState
    let current: () -> Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var level = 0
    @State private var leaving = false
    @State private var sending: Task<Void, Never>?
    @State private var message = ""

    var body: some View {
        if let game = room.kind, !room.finished, room.releaseId != nil, current() {
            let help = StudioJourneyHelp.lines(game, field: room.field)
            DisclosureGroup("本机提示与离开") {
                if level == 0 {
                    Button("查看一级玩法提示") { level = 1 }
                } else {
                    Text(verbatim: help.0)
                    if level == 1 {
                        Button("查看二级玩法提示") { level = 2; message = "" }
                    } else {
                        Text(verbatim: help.1)
                    }
                    Button("自愿报告本次提示层级") { send(level == 1 ? .first : .second) }
                        .disabled(sending != nil)
                }
                Text("查看提示不会上报。自愿报告只发送队伍、局、修订、场号和动作，用于分组周报。作者看不到个人记录。")
                    .font(.caption).foregroundStyle(.secondary)
                Button("离开本次试玩") { leaving = true }
                    .confirmationDialog("仅离开此页，不结束队伍的游戏。", isPresented: $leaving, titleVisibility: .visible) {
                        Button("直接离开，不报告") { clear(); dismiss() }
                        if sending == nil { Button("自愿报告离开意愿并离开") { send(.exit) } }
                        Button("留下", role: .cancel) {}
                    }
                if sending != nil { ProgressView() }
                if !message.isEmpty { Text(verbatim: message) }
            }
            .buttonStyle(.borderless)
            .onDisappear { clear() }
            .onChange(of: phase) { _, state in if state != .active { clear() } }
        }
    }

    private func send(_ kind: StudioJourneyObservation.Kind) {
        guard current(), phase == .active, sending == nil else { return }
        message = ""
        let report = StudioJourneyObservation(teamId: team, roomId: room.roomId, revision: room.revision,
                                              scene: room.scene, kind: kind, consent: true)
        sending = Task {
            defer { if !Task.isCancelled { sending = nil } }
            do {
                let receipt = try await api.observeJourney(report)
                guard current(), !Task.isCancelled else { return }
                guard receipt.matches(report) else { throw APIError.malformedResponse }
                message = "已收到自愿报告。"
            } catch {
                guard current(), !Task.isCancelled else { return }
                message = "未确认报告，可重试或直接离开。"
            }
            if kind == .exit, current(), !Task.isCancelled { dismiss() }
        }
    }

    private func clear() {
        sending?.cancel()
        sending = nil
        level = 0
        leaving = false
        message = ""
    }
}
#endif
