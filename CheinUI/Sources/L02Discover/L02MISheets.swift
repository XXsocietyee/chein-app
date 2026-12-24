import SwiftUI
import CheinDesign

/// Merchant side is always light (OWNER-DECISIONS #12, proto `a1-skin-1219f.js` A1.light = ['merchant-intro']):
/// inside this file `CheinColor` resolves to the light merchant roles of the one palette.
private enum CheinColor {
    private static let m = CheinPalette.merchant
    static let accent = m.accent
    static let destructive = m.destructive
    static let ground = m.ground
    static let primaryFill = m.primaryFill
    static let primaryText = m.primaryText
    static let sealInk = m.seal
    static let secondaryFill = m.systemFillStrong
    static let success = m.success
    static let surface = m.surface
    static let raised = m.raised
    static let textPrimary = m.textPrimary
    static let textSecondary = m.textSecondary
    static let textTertiary = m.textTertiary
    static let warning = m.warning
}

// Sheets for `merchant-intro`: mi-industry, mi-hours, mi-place, mi-claim (proto home-search/merchant.js).
// Presented as native sheets with medium ↔ large detents and a drag indicator (proto sheet drag + detents).

struct L02MISheetHead: View {
    let title: String
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang

    /// D header: large title on the left, round × on the right; the sheet's pinned button confirms.
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            Text(title)
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            CheinRoundButton(systemName: "xmark", label: L02Copy.close.text(lang), action: onClose)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
    }
}

extension View {
    /// Shared presentation for the merchant sheets: glass, sheet radius, medium ↔ large.
    /// proto openSheet: a sheet holding a form field (`<input>`) never opens at half height — it opens full (`full`).
    func l02miSheetChrome(full: Bool = false) -> some View {
        cheinPresentation(full ? .tall : .medium)
    }
}

/// Inline toast inside a sheet (the screen toast would sit behind the sheet).
struct L02MISheetToast: View {
    let text: String?

    var body: some View {
        if let text {
            Text(text)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
                .transition(.move(edge: .top).combined(with: .opacity))
                .accessibilityAddTraits(.isStaticText)
        }
    }
}

// MARK: mi-industry

struct L02MIIndustrySheet: View {
    @ObservedObject var draft: L02MerchantDraft
    let onDone: () -> Void
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var note: String?
    @State private var noteID = 0
    @State private var warn = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                L02MISheetHead(title: CheinCopy(zh: "行业类型", en: "Industry").text(lang), onClose: onClose)
                Text(CheinCopy(zh: "最多选 5 个，第一个会作为主要类型", en: "Pick up to 5; the first is the main type").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .l02Wrap()
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
                L02Flow(spacing: CheinRadius.s * 5 / 6) {
                    ForEach(L02MerchantCopy.industries, id: \.zh) { item in
                        L02MIChoiceChip(title: item.text(lang), isOn: draft.industry.contains(item.zh)) {
                            toggle(item.zh)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side + CheinRadius.xs / 4)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CheinButton(L02Copy.confirm.text(lang), action: onDone)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
                .cheinBottomFade(ground: CheinColor.surface)
        }
        .overlay(alignment: .top) {
            L02MISheetToast(text: note)
                .padding(.top, CheinSpace.rowHeight)
                .animation(CheinMotion.pop, value: note)
        }
        .cheinHaptic(.warning, trigger: warn)
        .task(id: noteID) {
            guard note != nil else { return }
            try? await Task.sleep(nanoseconds: L02Timing.beat * 3)
            note = nil
        }
        .l02miSheetChrome(full: true)
    }

    private func toggle(_ key: String) {
        if draft.industry.contains(key) {
            draft.industry.removeAll { $0 == key }
        } else if draft.industry.count >= 5 {
            warn += 1
            note = CheinCopy(zh: "最多选 5 个", en: "Pick up to 5").text(lang)
            noteID += 1
        } else {
            draft.industry.append(key)
        }
    }
}

// MARK: mi-hours

struct L02MIHoursSheet: View {
    @ObservedObject var draft: L02MerchantDraft
    let onDone: () -> Void
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var start = Date()
    @State private var end = Date()
    @State private var problem: CheinCopy?
    @State private var fail = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L02MISheetHead(title: CheinCopy(zh: "设置经营时间", en: "Set opening hours").text(lang), onClose: onClose)
                caption(CheinCopy(zh: "经营日", en: "Open days"))
                    .padding(.top, CheinRadius.xs / 2)
                days
                caption(CheinCopy(zh: "营业时段", en: "Hours"))
                times
                if let problem {
                    HStack(spacing: CheinRadius.xs * 0.75) {
                        Image(systemName: "exclamationmark.triangle")
                        Text(problem.text(lang)).l02Wrap()
                    }
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.destructive)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
                    .transition(.opacity)
                    .accessibilityAddTraits(.isStaticText)
                }
            }
            .animation(CheinMotion.glass, value: problem)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CheinButton(L02Copy.done.text(lang), action: finish)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
                .cheinBottomFade(ground: CheinColor.surface)
        }
        .cheinHaptic(.error, trigger: fail)
        .onAppear {
            start = L02MIClock.date(draft.start)
            end = L02MIClock.date(draft.end)
        }
        .l02miSheetChrome(full: true)
    }

    private func caption(_ title: CheinCopy) -> some View {
        HStack(spacing: CheinRadius.xs / 4) {
            Text(title.text(lang)).foregroundStyle(CheinColor.textTertiary)
            Text("*").foregroundStyle(CheinColor.destructive)
                .accessibilityLabel(Text(CheinCopy(zh: "必填", en: "Required").text(lang)))
        }
        .font(.chein(.footnote))
        .padding(.horizontal, CheinSpace.side * 2)
        .padding(.bottom, CheinRadius.xs)
    }

    private var days: some View {
        HStack(spacing: CheinRadius.xs) {
            ForEach(Array(L02MerchantCopy.days.enumerated()), id: \.offset) { index, day in
                L02MIDayButton(
                    title: day.text(lang),
                    label: CheinCopy(zh: "周" + day.zh, en: day.en).text(lang),
                    isOn: draft.days[index]
                ) {
                    draft.days[index].toggle()
                    problem = nil
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side + CheinRadius.xs / 4)
    }

    private var times: some View {
        HStack(alignment: .bottom, spacing: CheinRadius.s * 5 / 6) {
            timeBox(CheinCopy(zh: "开始时间", en: "Start time"), $start)
            Text(CheinCopy(zh: "至", en: "to").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minHeight: CheinSpace.cta - CheinRadius.xs / 2)
            timeBox(CheinCopy(zh: "结束时间", en: "End time"), $end)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.titleToContent - CheinRadius.xs / 4)
    }

    private func timeBox(_ title: CheinCopy, _ value: Binding<Date>) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs * 0.75) {
            Text(title.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
            DatePicker("", selection: value, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.compact)
                .environment(\.locale, Locale(identifier: "en_GB"))
                .tint(CheinColor.accent)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta - CheinRadius.xs / 2)
                .cheinFieldBackground(CheinRadius.continuous(CheinRadius.s))
                .onChange(of: value.wrappedValue) { _, _ in problem = nil }
                .accessibilityLabel(Text(title.text(lang)))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func finish() {
        let from = L02MIClock.text(start)
        let to = L02MIClock.text(end)
        if !draft.days.contains(true) {
            problem = CheinCopy(zh: "至少选择一个经营日", en: "Pick at least one open day")
            fail += 1
            return
        }
        if to <= from {
            problem = CheinCopy(zh: "结束时间需晚于开始时间", en: "End time must be after start time")
            fail += 1
            return
        }
        draft.start = from
        draft.end = to
        draft.hoursSet = true
        draft.errors["hours"] = nil
        onDone()
    }
}

/// proto `.mi-days button` — equal circles in a 7-column grid, blue when on (role=checkbox).
struct L02MIDayButton: View {
    let title: String
    let label: String
    let isOn: Bool
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.subhead, weight: .semibold))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .foregroundStyle(isOn ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
                .background(isOn ? CheinColor.accent : CheinColor.secondaryFill.opacity(0.6), in: Circle())
                .animation(CheinMotion.glass, value: isOn)
        }
        .buttonStyle(L02MIPress(scale: 0.9))
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .cheinHaptic(.selection, trigger: taps)
    }
}

enum L02MIClock {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    static func date(_ text: String) -> Date {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        let hour = parts.first ?? 9
        let minute = parts.count > 1 ? parts[1] : 0
        return Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }

    static func text(_ date: Date) -> String {
        formatter.string(from: date)
    }
}

// MARK: mi-place / mi-claim

struct L02MISearchField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: CheinRadius.xs * 0.75) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            TextField("", text: $text, prompt: Text(placeholder).foregroundColor(CheinColor.textSecondary))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .autocorrectionDisabled()
                .accessibilityLabel(Text(placeholder))
        }
        .padding(.horizontal, CheinRadius.xs + CheinRadius.xs / 4)
        .frame(minHeight: CheinHit.minimum - CheinRadius.xs)
        .cheinFieldBackground(CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
    }
}

/// proto `ui.cell` inside a `.group` (Revolut-card overrides): 62 pt row, padding 12/18, gap 16, optional 40 pt
/// round icon well, 17 pt medium title, 15 pt sub line in ink3 (wraps), chevron; no separators.
struct L02MICell: View {
    let title: String
    let sub: String
    var icon: String?
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinSpace.side) {
                if let icon {
                    Image(systemName: icon)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: L02MISheetMetric.icon, height: L02MISheetMetric.icon)
                        .background(CheinColor.secondaryFill.opacity(0.6), in: Circle())
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: CheinRadius.xs * 3 / 8) {
                    Text(title)
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    Text(sub)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l02Wrap()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02MIPress(scale: 1, wash: true))
        .cheinHaptic(.selection, trigger: taps)
    }
}

enum L02MISheetMetric {
    /// `.cell .ic{width:40px;height:40px;border-radius:22px}`
    static let icon: CGFloat = CheinSpace.titleToContent + CheinSpace.side
}

extension View {
    /// proto `.group` (Revolut card): radius 22, 6 pt inner top/bottom padding, 16 pt side margin.
    /// `empty` (a search with no match) hides the card instead of leaving an empty pill.
    func l02miSheetGroup(empty: Bool = false) -> some View {
        self
            .padding(.vertical, empty ? 0 : CheinRadius.xs * 0.75)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .opacity(empty ? 0 : 1)
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L02MIPlaceSheet: View {
    let onPick: (String) -> Void
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var query = ""

    private let places: [(String, String)] = [
        ("河畔咖啡", "静安区南苏州路 1247 号"),
        ("河畔咖啡（北苏州路店）", "虹口区北苏州路 400 号"),
        ("南苏州路 1247 号", "上海市静安区南苏州路")
    ]

    private var shown: [(String, String)] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return places }
        return places.filter { place in
            [place.0, place.1, L02MIText.value(place.0, .en), L02MIText.value(place.1, .en)]
                .contains { $0.localizedCaseInsensitiveContains(q) }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                L02MISheetHead(title: CheinCopy(zh: "选择店铺位置", en: "Choose the store location").text(lang), onClose: onClose)
                L02MISearchField(placeholder: CheinCopy(zh: "搜索地址或店名", en: "Search address or shop").text(lang), text: $query)
                VStack(spacing: 0) {
                    ForEach(Array(shown.enumerated()), id: \.offset) { _, place in
                        L02MICell(title: L02MIText.value(place.0, lang), sub: L02MIText.value(place.1, lang), icon: "mappin.and.ellipse") {
                            onPick(place.1)
                        }
                    }
                }
                .l02miSheetGroup(empty: shown.isEmpty)
                .padding(.bottom, CheinSpace.side + CheinRadius.xs / 4)
                .animation(CheinMotion.glass, value: query)
            }
        }
        .l02miSheetChrome(full: true)
    }
}

struct L02MIClaimStore {
    let name: CheinCopy
    let sub: CheinCopy
    let ask: CheinCopy
}

struct L02MIClaimSheet: View {
    let onPick: (L02MIClaimStore) -> Void
    let onClose: () -> Void
    /// QA-136: stores the account may claim, from a store search. The app has no store search (merchant back-office
    /// stays in the mini-program, owner decision #3), so the live sheet gets none and shows its empty state.
    /// Sample stores exist only for `#Preview`.
    var stores: [L02MIClaimStore] = []
    @Environment(\.cheinLang) private var lang
    @State private var query = ""

    private var shown: [L02MIClaimStore] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return stores }
        return stores.filter { $0.name.zh.contains(q) || $0.name.en.localizedCaseInsensitiveContains(q) || $0.sub.zh.contains(q) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L02MISheetHead(title: CheinCopy(zh: "认领已有门店", en: "Claim an existing store").text(lang), onClose: onClose)
                L02MISearchField(placeholder: CheinCopy(zh: "搜索门店名称", en: "Search store name").text(lang), text: $query)
                if shown.isEmpty {
                    Text((stores.isEmpty
                          ? CheinCopy(zh: "暂时搜不到可认领的门店", en: "No stores to claim right now")
                          : CheinCopy(zh: "没有找到这家门店", en: "No store matches")).text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side * 2)
                        .padding(.vertical, CheinRadius.xs)
                }
                VStack(spacing: 0) {
                    ForEach(Array(shown.enumerated()), id: \.offset) { _, store in
                        L02MICell(title: store.name.text(lang), sub: store.sub.text(lang)) {
                            onPick(store)
                        }
                    }
                }
                .l02miSheetGroup(empty: shown.isEmpty)
                .padding(.bottom, CheinRadius.s * 5 / 6 - CheinRadius.xs)
                .animation(CheinMotion.glass, value: query)
                Text(CheinCopy(zh: "找不到你的店？关闭后点「开始入驻」新建。", en: "Can't find your shop? Close this and tap \u{201C}Get started\u{201D} to create it.").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l02Wrap()
                    .padding(.horizontal, CheinSpace.side * 2)
                    .padding(.top, CheinRadius.xs)
                    .padding(.bottom, CheinSpace.titleToContent - CheinRadius.xs / 4)
            }
        }
        .l02miSheetChrome(full: true)
    }
}

/// Full-width hairline between grouped rows.
struct L02MIRule: View {
    var body: some View {
        Rectangle()
            .fill(CheinColor.secondaryFill)
            .frame(height: l02MIHairline)
            .frame(maxWidth: .infinity)
    }
}

#if DEBUG
/// Preview-only claimable stores (QA-136). Never shown by the live app.
enum L02MIClaimPreview {
    static let stores: [L02MIClaimStore] = [
        L02MIClaimStore(
            name: CheinCopy(zh: "河畔咖啡", en: "Riverside Coffee"),
            sub: CheinCopy(zh: "静安区南苏州路 1247 号 · 已有 128 位玩家到访", en: "1247 Nan Suzhou Rd, Jing'an · 128 players visited"),
            ask: CheinCopy(zh: "认领「河畔咖啡」？", en: "Claim \u{201C}Riverside Coffee\u{201D}?")
        ),
        L02MIClaimStore(
            name: CheinCopy(zh: "梧桐书房", en: "Wutong Study"),
            sub: CheinCopy(zh: "徐汇区武康路 99 号 · 已有 56 位玩家到访", en: "99 Wukang Rd, Xuhui · 56 players visited"),
            ask: CheinCopy(zh: "认领「梧桐书房」？", en: "Claim \u{201C}Wutong Study\u{201D}?")
        )
    ]
}

#Preview("认领已有门店") {
    L02MIClaimSheet(onPick: { _ in }, onClose: {}, stores: L02MIClaimPreview.stores)
}

#Preview("认领已有门店 · live") {
    L02MIClaimSheet(onPick: { _ in }, onClose: {})
}
#endif
