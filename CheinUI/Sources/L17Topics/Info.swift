import SwiftUI
import CheinDesign

struct L17InfoGuide: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L17Screen(title: L17Copy("城瘾玩法", "Chein games"), showsBack: true) {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                mode(L17Copy("城市定向", "City Orienteering"), "flag") { session.go("home") }
                mode(L17Copy("自由探索", "Free Explore"), "point.topleft.down.to.point.bottomright.curvepath") { session.go("home") }
                mode(L17Copy("漫游", "Roam"), "location.north.line") { session.go("roam") }
                L17Text(L17Copy("现成玩法", "Ready-made gameplay"), style: .title3, weight: .bold)
                    .padding(.top, L17Metric.section)
                templates
                L17Text(L17Copy("玩法文档", "Gameplay doc"), style: .title3, weight: .bold)
                    .padding(.top, L17Metric.section)
                docs
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.bottom, L17Metric.section)
        }
    }

    private func mode(_ title: CheinCopy, _ symbol: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: L17Metric.stack) {
            L17Icon(name: symbol)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Circle())
            L17Text(title, style: .title3, weight: .bold)
            Spacer()
            Button(action: action) {
                L17Text(L17Copy("去看看", "Take a look"), style: .subhead, weight: .semibold, color: CheinColor.primaryText)
                    .padding(.horizontal, L17Metric.inset)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L17PressStyle())
        }
        .padding(L17Metric.stack)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    @ViewBuilder
    private var templates: some View {
        switch session.pageState {
        case "loading":
            L17Skeleton(rows: 2)
        case "error":
            L17ErrorState(title: L17Copy("现成玩法加载失败", "Couldn’t load ready-made gameplay"), detail: L17Copy("网络异常，请重试", "Network error. Please try again"), retry: L17Copy("重新加载", "Reload")) {
                session.pageState = "normal"
            }
        case "empty":
            L17EmptyState(symbol: "sparkles", title: L17Copy("还没有上架的现成玩法", "No ready-made game modes listed yet"), actionTitle: L17Copy("去发布广场", "Post to the Plaza"), primary: false) {
                session.go("publish")
            }
        default:
            VStack(spacing: L17Metric.stack) {
                ForEach(L17Data.guideTemplates) { game in
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        Button(action: { session.go("template-detail") }) {
                            L17Mark(symbol: game.symbol).frame(width: L17Metric.cover, height: L17Metric.cover)
                        }
                        .buttonStyle(L17PressStyle())
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            Button(action: { session.go("template-detail") }) {
                                VStack(alignment: .leading, spacing: L17Metric.tight) {
                                    L17Text(game.title, style: .body, weight: .semibold)
                                    L17Text(game.short, style: .footnote, color: CheinColor.textSecondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(L17PressStyle())
                            HStack(alignment: .center, spacing: L17Metric.tight) {
                                L17Text(
                                    game.uses > 0 ? L17Copy("已玩 \(game.uses) 次", "Played \(game.uses) times") : L17Copy("", ""),
                                    style: .caption,
                                    color: CheinColor.textTertiary
                                )
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Button(action: { session.go("template-detail") }) {
                                    L17Text(L17Copy("开始", "Start"), style: .subhead, weight: .semibold, color: CheinColor.primaryText)
                                        .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum)
                                        .background(CheinColor.primaryFill, in: Capsule())
                                }
                                .buttonStyle(L17PressStyle())
                            }
                        }
                    }
                    .padding(L17Metric.stack)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                Button(action: { session.go("publish") }) {
                    HStack {
                        L17Text(L17Copy("更多玩法", "More games"), style: .footnote, color: CheinColor.textSecondary)
                        L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
            }
        }
    }

    @ViewBuilder
    private var docs: some View {
        switch session.pageState {
        case "loading":
            L17Skeleton(rows: 2)
        case "error":
            L17ErrorState(title: L17Copy("玩法文档加载失败", "Couldn’t load gameplay doc"), detail: L17Copy("网络异常，请重试", "Network error. Please try again"), retry: L17Copy("重试", "Retry")) {
                session.pageState = "normal"
            }
        case "empty":
            L17EmptyState(symbol: "doc.text", title: L17Copy("暂无玩法说明", "No game instructions yet"))
        default:
            VStack(spacing: 0) {
                ForEach(L17Data.docs) { doc in
                    Button(action: { open(doc) }) {
                        HStack(spacing: L17Metric.stack) {
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Text(doc.title, style: .body, weight: .semibold)
                                L17Text(doc.summary, style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer(minLength: L17Metric.tight)
                            L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
                        }
                        .padding(.horizontal, L17Metric.inset)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
    }

    private func open(_ doc: L17Doc) {
        L17Handoff.docID = doc.id
        session.docID = doc.id
        session.go("info-detail")
    }
}

struct L17InfoDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    private var doc: L17Doc { L17Data.doc(session.docID) }

    var body: some View {
        L17Screen(title: L17Copy("玩法详情", "Gameplay details"), trailing: {
            L17IconButton(name: "square.and.arrow.up", label: L17Copy("分享", "Share")) {
                session.show(.share(shareText))
            }
        }) {
            switch session.pageState {
            case "loading":
                L17Skeleton(rows: 4)
            case "missing-param":
                L17EmptyState(symbol: "info.circle", title: L17Copy("链接已失效", "Link has expired"), actionTitle: L17Copy("返回", "Back"), primary: false) {
                    dismiss()
                }
            case "unavailable":
                L17EmptyState(symbol: "doc.text", title: L17Copy("这篇玩法说明不在了", "This game guide is gone"), actionTitle: L17Copy("返回玩法列表", "Back to game modes"), primary: false) {
                    session.go("info-guide")
                }
            case "error":
                L17ErrorState(title: L17Copy("加载失败", "Couldn't load")) { session.pageState = "normal" }
            default:
                content
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17Text(doc.title, style: .title2, weight: .bold)
            HStack {
                L17Text(doc.time, style: .footnote, color: CheinColor.textTertiary)
                Spacer()
                Button(action: { session.show(.share(shareText)) }) {
                    L17Text(L17Copy("分享", "Share"), style: .footnote, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
            }
            ForEach(Array(doc.blocks.enumerated()), id: \.offset) { index, block in
                blockView(block, index: index)
            }
            L17Text(L17Copy("更多玩法说明", "More game instructions"), style: .title3, weight: .bold)
                .padding(.top, L17Metric.section)
            VStack(spacing: 0) {
                ForEach(L17Data.docs.filter { $0.id != doc.id }) { other in
                    Button(action: {
                        L17Handoff.docID = other.id
                        session.docID = other.id
                        session.go("info-detail")
                    }) {
                        HStack(spacing: L17Metric.stack) {
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Text(other.title, style: .body, weight: .semibold)
                                L17Text(other.summary, style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer(minLength: L17Metric.tight)
                            L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
                        }
                        .padding(.horizontal, L17Metric.inset)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .padding(L17Metric.inset)
    }

    @ViewBuilder
    private func blockView(_ block: L17Block, index: Int) -> some View {
        let blocks = doc.blocks
        if index > 0, case .link = block, case .paragraph = blocks[index - 1] {
            EmptyView()
        } else if case .paragraph(let copy) = block,
                  index + 1 < blocks.count,
                  case .link(let link, let page) = blocks[index + 1] {
            Button(action: { session.go(page) }) {
                (Text(copy.text(lang)).foregroundStyle(CheinColor.textSecondary) + Text(" ") + Text(link.text(lang)).foregroundStyle(CheinColor.accent))
                    .font(.chein(.body))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(L17PressStyle())
        } else {
            switch block {
            case .heading(let copy):
                L17Text(copy, style: .title3, weight: .semibold).padding(.top, L17Metric.stack)
            case .paragraph(let copy):
                L17Text(copy, style: .body, color: CheinColor.textSecondary)
            case .bullets(let items):
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .top, spacing: L17Metric.tight) {
                            Circle().fill(CheinColor.textTertiary).frame(width: L17Metric.tight, height: L17Metric.tight).padding(.top, L17Metric.tight)
                            L17Text(item, style: .body, color: CheinColor.textSecondary)
                        }
                    }
                }
            case .link(let copy, let page):
                Button(action: { session.go(page) }) {
                    L17Text(copy, style: .body, weight: .semibold, color: CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(L17PressStyle())
            }
        }
    }

    private var shareText: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(doc.title.text(lang))"
    }
}
