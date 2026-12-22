import SwiftUI
import CheinDesign
import CoreTransferable
import UniformTypeIdentifiers

private struct ReviewCSV: Transferable, Equatable {
    let storyID: UUID
    let version: Int
    let sceneID: UUID?

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { item in
            guard let bytes = await PlayReviewEvent.csv(storyID: item.storyID, version: item.version,
                                                       sceneID: item.sceneID) else { throw CancellationError() }
            return bytes
        }
        .suggestedFileName("playtest.csv")
    }
}

@MainActor struct PlayReviewView: View {
    let storyID: UUID
    let version: Int
    let sceneID: UUID?
    @AppStorage(PlayReviewEvent.consentKey) private var enabled = false
    @State private var scores = Array(repeating: -1, count: 10)
    @State private var rows = [PlayReviewEvent.Sample]()
    @State private var confirm = false
    @State private var expanded = false
    @State private var round = 1
    private var export: ReviewCSV { .init(storyID: storyID, version: version, sceneID: sceneID) }
    private let names = ["城市关联", "玩法深度", "开场", "操作反馈", "人物情感", "选择后果", "视听", "合作", "可及性", "回味"]
    private let actions = ["进入", "求助", "答错", "解决", "完成故事", "中途退出", "重玩"]
    var body: some View {
        DisclosureGroup("本机试玩评审 · 待 UI 设计", isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 12) {
                Text("自愿记录本机所有主题的试玩次数，最多保留最近 512 条场景记录。只在你主动分享时导出，关闭将清空本机记录。")
                Toggle("开启本机试玩记录", isOn: Binding(get: { enabled }, set: { value in
                    if value { enabled = true } else { confirm = true }
                })).toggleStyle(.chein).accessibilityIdentifier("playreview.consent")
                if enabled {
                    Picker("本版记录轮次", selection: Binding(get: { round }, set: { choice in
                        PlayReviewEvent.selectRound(choice, storyID: storyID, version: version)
                        refresh()
                    })) {
                        Text("第一轮").tag(1)
                        Text("第二轮").tag(2)
                    }
                    .pickerStyle(.segmented) // default-ok: short two-way choice inside a game/studio panel (city-play port)
                    .accessibilityIdentifier("playreview.round")
                    Button("刷新本版记录") { refresh() }
                    if !rows.isEmpty {
                        Text("CSV 仅含作品和场景编号、版本、轮次和动作次数。分享后的副本需自行管理。").font(.caption)
                        ShareLink(item: export, preview: SharePreview("playtest.csv")) {
                            Label(sceneID == nil ? "分享本版两轮汇总 CSV" : "分享本场两轮汇总 CSV",
                                  systemImage: "square.and.arrow.up")
                        }
                        .accessibilityIdentifier("playreview.share")
                    }
                    let visible = rows.filter { $0.round == round }
                    if visible.isEmpty { Text("还没有本轮记录") }
                    ForEach(visible, id: \.sceneID) { row in
                        let counts = PlayReviewEvent.Action.allCases.enumerated().map { offset, action in
                            "\(actions[offset]) \(row.count(action))"
                        }
                        Text(verbatim: "\(row.sceneID.uuidString.suffix(6))  " + counts.joined(separator: " · ")).font(.caption.monospacedDigit())
                        if row.count(.wrong) >= 3 {
                            Text("复查线索是否可见，以及答错后的提示。").font(.caption)
                        }
                    }
                }
                Text("整局独立评分 · 本次计算不保存").font(.headline)
                ForEach(names.indices, id: \.self) { i in
                    Stepper(value: $scores[i], in: -1...10) {
                        Text(verbatim: "\(names[i])　\(scores[i] < 0 ? "未评" : String(scores[i])) / 10")
                    }
                }
                if let grade = PlayReviewEvent.grade(scores) {
                    Text(verbatim: String(format: "本次自评 %.1f / 100", grade)).bold()
                }
            }.padding(.vertical)
        }
        .onAppear { refresh() }
        .onChange(of: export) { _, _ in refresh() }
        .onChange(of: expanded) { _, open in if open { refresh() } }
        .onChange(of: enabled) { _, _ in refresh() }
        .confirmationDialog("清空这台设备上所有主题的试玩记录？", isPresented: $confirm, titleVisibility: .visible) {
            Button("清空并关闭", role: .destructive) { PlayReviewEvent.erase(); enabled = false; rows = [] }
        }
    }
    private func refresh() {
        round = PlayReviewEvent.round(storyID: storyID, version: version)
        rows = PlayReviewEvent.samples().filter { $0.storyID == storyID && $0.version == version && (sceneID == nil || $0.sceneID == sceneID) }.reversed()
    }
}
