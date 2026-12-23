import CheinDesign
import CheinRoute
import SwiftUI

private enum L17RunStoreKey: EnvironmentKey {
    static let defaultValue: L17RunStore? = nil
}

extension EnvironmentValues {
    /// The theme page's own runs, for the sheet its stage presents. Nil on sample pages.
    var l17Runs: L17RunStore? {
        get { self[L17RunStoreKey.self] }
        set { self[L17RunStoreKey.self] = newValue }
    }
}

/// zz-opt.js `tto-history`.
struct L17RunHistorySheet: View {
    @Binding var session: L17Session
    @Environment(\.l17Runs) private var store
    @Environment(\.cheinLang) private var lang

    #if DEBUG
    private static let samples = [
        L17RunRow(id: 0, when: L17Copy("12月6日 19:40", "Dec 6, 19:40"), line: L17Copy("通关 · 第 12 名 · 6/6 站 · 3.4 公里 · 186 分钟", "Cleared · 12th · 6/6 stops · 3.4 km · 186 min"), won: true, report: ["readonly": "1", "run": "0"]),
        L17RunRow(id: 1, when: L17Copy("11月22日 14:05", "Nov 22, 14:05"), line: L17Copy("中途结束 · 第 2 章 · 4/6 站 · 2.1 公里 · 142 分钟", "Stopped midway · chapter 2 · 4/6 stops · 2.1 km · 142 min"), won: false, report: ["readonly": "1", "run": "1"])
    ]
    #endif

    /// As high as its rows, up to the large height; past that it scrolls (the kit's `cheinSheetBody` reports the height to
    /// the medium presentation of `L17StageLevel`). × leading and the title centred, as the other kit sheets.
    /// The rows stay lazy, so the paging row at the end only asks for the next page while it is on screen.
    var body: some View {
        CheinSheetRoot {
            LazyVStack(alignment: .leading, spacing: CheinRadius.s - 2) {
                if let store {
                    L17LiveRunRows(store: store, open: open)
                } else {
                    #if DEBUG
                    if !L17Live.isLive { ForEach(Self.samples) { L17RunRowView(row: $0, open: open) } }
                    #endif
                }
                L17Text(L17Copy("战报只读，记录不会因为重玩而被覆盖。", "The report is read-only. A replay does not overwrite the record."), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinRadius.s - 2)
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.bottom, L17Metric.inset)
            .cheinSheetBody()
            .cheinSheetBar(L17Copy("游玩记录", "Run history").text(lang)) { session.dismissSheet() }
        }
    }

    private func open(_ row: L17RunRow) {
        session.dismissSheets()
        session.go(CheinLink.to("journey-report"), params: row.report)
    }
}

private struct L17LiveRunRows: View {
    @ObservedObject var store: L17RunStore
    let open: (L17RunRow) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ForEach(store.runs) { L17RunRowView(row: L17RunText.row($0, topicID: store.topicID), open: open) }
        if store.moreFailed {
            CheinButton(L17Copy("重试", "Try again").text(lang), kind: .secondary) { more() }
        } else if store.next != nil {
            ProgressView()
                .tint(CheinPaper.ink2)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .onAppear { more() }
                // Asks again after each page, also after one that added no row.
                .id(store.next)
        }
    }

    private func more() {
        guard let data = L17Live.provider else { return }
        Task { await store.readMore(from: data) }
    }
}

private struct L17RunRowView: View {
    let row: L17RunRow
    let open: (L17RunRow) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button { open(row) } label: {
            HStack(spacing: CheinRadius.s) {
                L17Icon(name: row.won ? "medal" : "clock")
                    .frame(width: CheinSpace.sectionTop + 4, height: CheinSpace.sectionTop + 4)
                    .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.xs))
                VStack(alignment: .leading, spacing: 2) {
                    L17Text(row.when, style: .subhead, weight: .semibold)
                    if !row.line.zh.isEmpty { L17Text(row.line, style: .footnote, color: CheinColor.textTertiary) }
                }
                Spacer(minLength: L17Metric.tight)
                L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinRadius.s + 2)
            .padding(.vertical, CheinRadius.s + 1)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta + 4, alignment: .leading)
            .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.m))
            .overlay(CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text([row.when, row.line, L17Copy("查看战报", "View the report")].map { $0.text(lang) }.filter { !$0.isEmpty }.joined(separator: "，")))
    }
}
