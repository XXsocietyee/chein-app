import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// sc-merchant-home — the mini-program merchant home (pages/merchant/index: hero · 累计收入 · four round quick
// actions · block-level to-do rows) with the one new collectible row (proto merchant.js `ROW`). Merchant side:
// always light (`cheinMerchantSide`).

struct L21MerchantHomePage: View {
    @State var state: String
    @State var statsOpen = false
    @State var toast: String?
    @State var open = true
    @EnvironmentObject private var nav: L21Nav
    @Environment(\.cheinLang) private var lang

    init(initial: String) {
        _state = State(initialValue: initial)
    }

    private var palette: CheinPalette { .merchant }
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var samples: Bool { L21Live.samples("sc-merchant-home") }
    private var row: String { nav.merchantRow ?? state }

    var body: some View {
        ScrollView {
            if samples {
                content
            } else {
                CheinUnavailable()
            }
        }
        .background(palette.ground.ignoresSafeArea())
        .navigationTitle("")
        .l21LargeTitle(false)
        .toolbar { ToolbarItem(placement: .navigation) { L21RootBackButton() } }
        .cheinMerchantSide()
        .cheinSheet(isPresented: $statsOpen) {
            L21MerchantStatsSheet { action in
                statsOpen = false
                // One presentation at a time: the next cover goes up once the sheet is down.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(450))
                    switch action {
                    case "edit": nav.open("sc-make", state: "details")
                    case "remove": nav.merchantRow = "none"
                    case "pause": nav.merchantRow = "paused"
                    case "replace": nav.open("sc-make", state: "import")
                    default: nav.open("sc-find", state: "placed")
                    }
                }
            }
            .cheinMerchantSide()
        }
        .l21Toast($toast)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero
            revenue
            actions
            alertRow
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 28)
            HStack(alignment: .firstTextBaseline) {
                Text(t("项目", "Projects"))
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(t("全部", "All")) { toast = t("全部项目", "All projects") }
                    .font(.chein(.subhead))
                    .foregroundStyle(palette.textSecondary)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 32)
            .padding(.bottom, 12)
            project
                .padding(.horizontal, CheinSpace.side)
        }
        .padding(.bottom, 140)
    }

    private var hero: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text(t("Hi，河畔咖啡", "Hi, Riverside Coffee"))
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                Button {
                    open.toggle()
                    toast = open ? t("已开始营业", "Open") : t("已打烊", "Closed")
                } label: {
                    HStack(spacing: 6) {
                        Circle().fill(open ? palette.success : palette.textTertiary).frame(width: 7, height: 7)
                        Text(open ? t("营业中", "Open") : t("已打烊", "Closed")).font(.chein(.footnote))
                    }
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 28)
                    .background(palette.surface, in: Capsule())
                }
                .buttonStyle(.cheinPill)
            }
            Spacer(minLength: 8)
            Button { toast = t("品牌资料", "Brand profile") } label: {
                CheinPicture(L21Sample.shopPicture)
                    .frame(width: 60, height: 60)
                    .clipShape(Circle())
            }
            .buttonStyle(.cheinPill)
            .accessibilityLabel(Text(t("管理品牌资料", "Manage brand profile")))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 8)
    }

    private var revenue: some View {
        VStack(spacing: 4) {
            Text(t("累计收入", "Total income"))
                .font(.chein(.footnote))
                .foregroundStyle(palette.textSecondary)
            Text(verbatim: "¥12,840.50")
                .font(.cheinDisplay(47, relativeTo: .largeTitle))
                .monospacedDigit()
                .foregroundStyle(palette.textPrimary)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 18)
        .accessibilityElement(children: .combine)
    }

    private var actions: some View {
        HStack(alignment: .top) {
            L21MerchantAction(symbol: "qrcode.viewfinder", title: t("扫码", "Scan")) { toast = t("扫码", "Scan") }
            Spacer(minLength: 4)
            L21MerchantAction(symbol: "person.2.fill", title: t("客户", "Customers")) { toast = t("客户", "Customers") }
            Spacer(minLength: 4)
            L21MerchantAction(symbol: "bag.fill", title: t("财务", "Finance")) { toast = t("财务", "Finance") }
            Spacer(minLength: 4)
            Menu {
                ForEach([t("协作邀请", "Partner invites"), t("退款售后", "Refunds"), t("核销记录", "Redemptions"), t("手输码", "Enter code"), t("品牌资料", "Brand profile")], id: \.self) { title in
                    Button(title) { toast = title }
                }
            } label: {
                L21MerchantActionFace(symbol: "ellipsis", title: t("更多", "More"))
            }
            .accessibilityLabel(Text(t("更多", "More")))
        }
        .padding(.horizontal, CheinSpace.side + 10)
        .padding(.top, 24)
    }

    @ViewBuilder private var alertRow: some View {
        switch row {
        case "review":
            L21MerchantAlert(dot: palette.warning, title: t("招牌收藏品「河畔铜壶」待审核", "Signature collectible “Riverside Kettle” in review")) {
                nav.open("sc-make", state: "submitted")
            }
        case "rejected":
            L21MerchantAlert(dot: palette.destructive, title: t("招牌收藏品未通过，看看原因", "Signature collectible not approved — see why")) {
                nav.open("sc-make", state: "rejected")
            }
        case "live", "paused":
            L21MerchantLiveRow(paused: row == "paused") { statsOpen = true }
        default:
            L21MerchantAlert(dot: palette.accent, title: t("把招牌做成收藏品，玩家到店才能收下", "Turn your signature item into a collectible players collect on site")) {
                nav.open("sc-make", state: "intro")
            }
        }
    }

    private var project: some View {
        Button { toast = t("外滩夜行计划", "Bund Night Walk") } label: {
            VStack(alignment: .leading, spacing: 0) {
                CheinPicture(L21Sample.projectPicture)
                    .frame(height: 120)
                    .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 3) {
                    Text(t("外滩夜行计划", "Bund Night Walk")).font(.chein(.body, weight: .semibold)).foregroundStyle(palette.textPrimary)
                    Text(t("承接第 3 站 · 今日 6 人到店", "Stop 3 · 6 visitors today")).font(.chein(.footnote)).foregroundStyle(palette.textSecondary)
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        }
        .buttonStyle(.cheinCard)
    }
}

struct L21MerchantActionFace: View {
    let symbol: String
    let title: String
    private var palette: CheinPalette { .merchant }

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .frame(width: 64, height: 64)
                .background(palette.surface, in: Circle())
            Text(title)
                .font(.chein(.footnote))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(minWidth: 64)
    }
}

struct L21MerchantAction: View {
    let symbol: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { L21MerchantActionFace(symbol: symbol, title: title) }
            .buttonStyle(.cheinPill)
            .accessibilityLabel(Text(title))
    }
}

/// `.scm-alert`: one to-do row (dot · text · chevron).
struct L21MerchantAlert: View {
    let dot: Color
    let title: String
    let action: () -> Void
    private var palette: CheinPalette { .merchant }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Circle().fill(dot).frame(width: 8, height: 8).accessibilityHidden(true)
                Text(title)
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(palette.textPrimary)
                    .l21Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(palette.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 52)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        }
        .buttonStyle(.cheinCard)
    }
}

/// `.scm-alert.big`: the live collectible with this week's finds and collectors (or paused).
struct L21MerchantLiveRow: View {
    let paused: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    private var palette: CheinPalette { .merchant }
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                L21Sticker(art: "kettle", size: 40)
                    .opacity(paused ? 0.45 : 1)
                    .frame(width: 56, height: 56)
                    .background(palette.raised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(paused ? t("河畔铜壶 · 已暂停", "Riverside Kettle · Paused") : t("河畔铜壶", "Riverside Kettle"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                    if paused {
                        Text(t("玩家暂时找不到它，已收下的不受影响", "Players can't find it for now; collected ones stay"))
                            .font(.chein(.footnote))
                            .foregroundStyle(palette.textSecondary)
                            .l21Wrap()
                    } else {
                        HStack(spacing: 16) {
                            stat("23", t("本周被找到", "found this week"))
                            stat("118", t("收藏者", "collectors"))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(palette.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.leading, 10)
            .padding(.trailing, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 76)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        }
        .buttonStyle(.cheinCard)
        .accessibilityElement(children: .combine)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        (Text(value).font(.chein(.subhead, weight: .semibold)).foregroundStyle(palette.textPrimary)
         + Text(" " + label).font(.chein(.footnote)).foregroundStyle(palette.textSecondary))
    }
}

/// `scm-stats`: finds this week, collectors, the last 7 days, and the merchant's actions.
struct L21MerchantStatsSheet: View {
    let act: (String) -> Void
    @State var more = false
    @State var confirmRemove = false
    @Environment(\.cheinLang) private var lang
    private var palette: CheinPalette { .merchant }
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    private var bars: [Int] { [6, 2, 4, 3, 1, 3, 4] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(t("河畔铜壶", "Riverside Kettle"))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 6) {
                    L21Chip.rarity(.common, lang: lang)
                    L21Chip(title: t("已上线", "Live"), tone: .green)
                }
                .padding(.top, 12)
                .padding(.bottom, 12)
                HStack(spacing: 8) {
                    tile("23", t("本周被找到", "Found this week"))
                    tile("118", t("收藏者", "Collectors"))
                    tile("412", t("上线以来", "Since launch"))
                }
                .padding(.bottom, 14)
                chart
                L21Foot(text: t("只统计在店里收下的次数。收藏品不能买卖或转让，所以这里没有成交数据", "Only in-shop collects are counted. Collectibles can't be sold or traded, so there are no sales here."))
                HStack(spacing: 10) {
                    CheinCapsuleButton(t("编辑故事", "Edit story"), kind: .secondary, haptic: .light) { act("edit") }
                    CheinCapsuleButton(t("更多", "More"), kind: .secondary, haptic: .light) { more = true }
                }
                .padding(.top, 14)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 28)
            .padding(.bottom, 14)
        }
        .background(palette.sheet.ignoresSafeArea())
        .cheinActions(t("河畔铜壶", "Riverside Kettle"), isPresented: $more, actions: [
            CheinPopupAction(t("下架", "Remove"), role: .destructive) { confirmRemove = true },
            CheinPopupAction(t("暂停展示", "Pause")) { act("pause") },
            CheinPopupAction(t("更换模型", "Replace model")) { act("replace") },
            CheinPopupAction(t("看看玩家看到的样子", "See what players see")) { act("preview") }
        ])
        .cheinAlert(t("下架这个收藏品？", "Remove this collectible?"),
                    message: t("玩家再也找不到它，已经收下的人还会留着", "Players can no longer find it; people who collected it keep it."),
                    isPresented: $confirmRemove,
                    actions: [CheinPopupAction(t("下架", "Remove"), role: .destructive) { act("remove") }])
    }

    private func tile(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.chein(.title2, weight: .semibold)).foregroundStyle(palette.textPrimary).monospacedDigit()
            Text(label).font(.chein(.caption)).foregroundStyle(palette.textSecondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.raised, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var chart: some View {
        let days = [t("周五", "Fri"), t("周六", "Sat"), t("周日", "Sun"), t("周一", "Mon"), t("周二", "Tue"), t("周三", "Wed"), t("今天", "Today")]
        return VStack(spacing: 6) {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(bars.indices, id: \.self) { index in
                    UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4, style: .continuous)
                        .fill(index == bars.count - 1 ? palette.textPrimary : palette.textTertiary)
                        .frame(height: CGFloat(bars[index]) * 13)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 80, alignment: .bottom)
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .background(palette.raised, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
            HStack(spacing: 8) {
                ForEach(days, id: \.self) { day in
                    Text(day).font(.chein(.caption)).foregroundStyle(palette.textSecondary).frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 12)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(t("最近 7 天被找到的次数：", "Finds in the last 7 days: ") + bars.map(String.init).joined(separator: ", ")))
    }
}

#if DEBUG
private struct L21MerchantPreview: View {
    let state: String
    var body: some View {
        NavigationStack { L21MerchantHomePage(initial: state) }
            .environmentObject(L21Nav())
    }
}

#Preview("sc-merchant-home none") { L21MerchantPreview(state: "none") }
#Preview("sc-merchant-home review") { L21MerchantPreview(state: "review") }
#Preview("sc-merchant-home rejected") { L21MerchantPreview(state: "rejected") }
#Preview("sc-merchant-home live") { L21MerchantPreview(state: "live") }
#Preview("sc-merchant-home paused") { L21MerchantPreview(state: "paused") }
#endif
