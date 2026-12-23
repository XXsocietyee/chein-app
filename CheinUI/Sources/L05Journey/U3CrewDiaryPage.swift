import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// u3 · crew-diary (本周城市日记) — handoff/u3/crew-diary.md + .html (12-22), prototype pages/zzzzzz-u3/crew-diary.js.
//
// Seven days, one large photo a day. The day's photo fills the top of the page under the bar; on it the system back,
// a glass group pill (a system `Menu`: group, week, open club, 分享设置) and share (`ShareLink`); bottom left the
// place in small and the weekday in 52 pt; seven day circles on the photo's lower edge. Under it who went where.
//
// Kept from `CrewDiaryPage` (RecapPages.swift, still in place): group switch, day pick, profile and group links,
// the empty-week action, signed-out, loading, the share poster and the footprint consent with 删除我的位置记录.
// Dropped as drawn: the four statistics, the photo grid, the faces row and the 每周日 21:00 更新 line.
//
// Consent: one switch per group, every switch off until the player turns one on. The player's own entries only show
// in the groups they share with; they can also remove one entry (long press → 从日记删除).

struct U3CrewDiaryPage: View {
    @Binding var state: String
    @State private var group: U3CrewDiaryGroup
    @State private var weekIndex = 0
    @State private var day: Int
    @State private var weeks: [U3CrewDiaryGroup: [U3CrewDiaryWeek]]
    @State private var sharing: Set<U3CrewDiaryGroup>
    @State private var consent: U3CrewDiaryConsentMode?
    @State private var photo: U3CrewDiaryPhotoItem?
    @State private var rollsUp = true
    @State private var weekFromLeading = true
    @Namespace private var photoSpace
    @Environment(\.l05) private var l05
    @Environment(\.cheinPushedPage) private var cheinPushedPage
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var avatarSize: CGFloat = 46
    @ScaledMetric(relativeTo: .body) private var thumbSize: CGFloat = 44
    @ScaledMetric(relativeTo: .caption) private var circleSize: CGFloat = 44

    /// The drawing's 452 / 716 photo share of the screen, on a 6.1-inch phone (spec: about 450 pt under the bar).
    private let headerHeight: CGFloat = 530

    init(state: Binding<String>) {
        _state = state
        let start = state.wrappedValue
        let opening: U3CrewDiaryGroup = start == "friends" ? .friends : .club
        var all: [U3CrewDiaryGroup: [U3CrewDiaryWeek]] = [:]
        for item in U3CrewDiaryGroup.allCases {
            all[item] = start == "empty" ? [U3CrewDiaryWeek.empty(month: 12, firstDate: 14)] : U3CrewDiaryData.weeks(item)
        }
        let first = all[opening]?.first ?? U3CrewDiaryWeek.empty(month: 12, firstDate: 14)
        _group = State(initialValue: opening)
        _weeks = State(initialValue: all)
        _day = State(initialValue: start == "empty-day" ? 0 : U3CrewDiaryData.openingDay(first, group: opening, isThisWeek: true))
        // The player said yes for the group the state shows; first visit and not-sharing start with every switch off.
        _sharing = State(initialValue: start == "consent" || start == "not-sharing" ? [] : [opening])
    }

    private func t(_ copy: CheinCopy) -> String { copy.text(lang) }
    private var samples: Bool { L05Recap.samples("crew-diary") }
    private var groupWeeks: [U3CrewDiaryWeek] { weeks[group] ?? [] }
    private var week: U3CrewDiaryWeek { groupWeeks.indices.contains(weekIndex) ? groupWeeks[weekIndex] : .empty(month: 12, firstDate: 14) }
    private var showsDiary: Bool { samples && state != "loading" && state != "signed-out" }

    private func visible(_ index: Int) -> [U3CrewDiaryEntry] {
        guard week.days.indices.contains(index) else { return [] }
        return week.days[index].entries.filter { !$0.isMine || sharing.contains(group) }
    }

    private var isEmptyWeek: Bool { (0..<7).allSatisfy { visible($0).isEmpty } }
    private var hidesOwnEntries: Bool { !sharing.contains(group) && week.days.contains { $0.entries.contains(where: \.isMine) } }
    private var coverKey: String { "\(group.rawValue)-\(weekIndex)-\(day)" }

    private var smallLine: String {
        if isEmptyWeek { return t(week.range) }
        return visible(day).isEmpty ? t(CheinCopy(zh: "没有人出门", en: "Nobody went out")) : week.days[day].place
    }

    // MARK: body

    var body: some View {
        ScrollView {
            if !samples {
                CheinUnavailable().padding(.top, 120)
            } else {
                switch state {
                case "loading": loading
                case "signed-out":
                    L05Status(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后查看城市日记", en: "Sign in to see the city diary"),
                        actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                        action: { l05.open("login") },
                        boxed: true
                    )
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 160)
                default: diary
                }
            }
        }
        .scrollIndicators(.hidden)
        .modifier(U3CrewDiaryUnderBar(active: showsDiary || state == "loading"))
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(t(CheinCopy(zh: "本周城市日记", en: "This week's city diary")))
        .l05TitleMode(large: false)
        .toolbar {
            if L05Bridge.drawsOwnBack(
                canGoBack: l05.canGoBack,
                systemBack: L05Bridge.hasSystemBack(pushed: l05.pushed, cheinPushedPage: cheinPushedPage)
            ) {
                ToolbarItem(placement: .l05Lead) {
                    L05Back(overImage: true) { l05.back() }
                }
            }
            if showsDiary {
                ToolbarItem(placement: .principal) { groupMenu }
                ToolbarItem(placement: .primaryAction) {
                    L05RecapShare(title: t(CheinCopy(zh: "本周城市日记", en: "This week's city diary")), subtitle: t(week.range))
                }
            }
        }
        .sheet(item: $consent, onDismiss: consentClosed) { mode in
            U3CrewDiaryConsent(mode: mode, sharing: $sharing, notice: { l05.notice($0) }) { consent = nil }
        }
        .cheinCover(item: $photo, showsClose: false) { item in
            // the whole photo is the close button: tap again = back to its place
            U3CrewDiaryPhotoViewer(item: item, namespace: photoSpace)
        }
        .cheinHaptic(.selection, trigger: day)
        .onAppear {
            guard samples else { return }
            if state == "consent" { consent = .first }
            if state == "photo-open", let first = visible(day).first { photo = U3CrewDiaryPhotoItem(id: first.id, path: first.photo) }
        }
    }

    /// The first-visit sheet closed by 开始分享, 先不用 or a swipe: the review state follows what the player chose.
    private func consentClosed() {
        if state == "consent" { state = sharing.isEmpty ? "not-sharing" : "normal" }
    }

    // MARK: diary

    private var diary: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if isEmptyWeek {
                emptyWeek
            } else {
                people
                if hidesOwnEntries { sharingHint }
            }
            Color.clear.frame(height: 60).accessibilityHidden(true)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 140)
            Text(smallLine)
                .font(.chein(.subhead))
                .foregroundStyle(Color.white.opacity(0.9)) // text on the photo: fixed white over the gradient (4.5:1)
            weekdayWord
            weekRow
                .padding(.top, 22)
                .padding(.horizontal, -10)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, minHeight: headerHeight, alignment: .bottomLeading)
        .background(alignment: .bottom) { coverLayer }
    }

    /// The day's photo: cross-fades .35 s on a day change, stretches when the page is pulled down at the top.
    private var coverLayer: some View {
        ZStack {
            CheinColor.surface
            if !isEmptyWeek, !visible(day).isEmpty {
                CheinPicture(week.days[day].cover)
                    .id(coverKey)
                    .transition(.opacity)
            }
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.55), location: 0),
                    .init(color: .clear, location: 0.26),
                    .init(color: .clear, location: 0.42),
                    .init(color: CheinColor.ground, location: 0.98)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .animation(.easeInOut(duration: 0.35), value: coverKey)
        .visualEffect { content, proxy in
            let pull = max(0, proxy.frame(in: .scrollView).minY)
            return content.scaleEffect(1 + pull / max(proxy.size.height, 1), anchor: .bottom)
        }
        .accessibilityHidden(true)
    }

    private var weekdayWord: some View {
        ZStack(alignment: .leading) {
            Text(t(U3CrewDiaryData.weekdays[day]))
                .font(.cheinDisplay(52, relativeTo: .largeTitle))
                .foregroundStyle(Color.white)
                .id("\(coverKey)-word")
                .transition(reduceMotion ? .opacity : .push(from: rollsUp ? .bottom : .top))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipped()
        .accessibilityAddTraits(.isHeader)
    }

    private func dayLabel(_ index: Int) -> String {
        let rows = visible(index)
        let weekday = t(U3CrewDiaryData.weekdays[index])
        let comma = lang == .en ? ", " : "，"
        if rows.isEmpty { return weekday + comma + t(CheinCopy(zh: "没有人出门", en: "nobody went out")) }
        let count = CheinCopy(zh: "\(rows.count) 人", en: rows.count == 1 ? "1 person" : "\(rows.count) people")
        return weekday + comma + week.days[index].place + comma + t(count)
    }

    private var weekRow: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { index in
                dayButton(index).frame(maxWidth: .infinity)
            }
        }
        .id("\(group.rawValue)-\(weekIndex)")
        .transition(reduceMotion ? .opacity : .push(from: weekFromLeading ? .leading : .trailing))
        .simultaneousGesture(
            DragGesture(minimumDistance: 24).onEnded { value in
                if value.translation.width > 50 { changeWeek(to: weekIndex + 1) } else if value.translation.width < -50 { changeWeek(to: weekIndex - 1) }
            }
        )
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text(t(CheinCopy(zh: "上周", en: "Last week")))) { changeWeek(to: weekIndex + 1) }
        .accessibilityAction(named: Text(t(CheinCopy(zh: "本周", en: "This week")))) { changeWeek(to: weekIndex - 1) }
    }

    private func dayButton(_ index: Int) -> some View {
        let rows = visible(index)
        let selected = index == day
        return Button { select(index) } label: {
            VStack(spacing: 6) {
                ZStack {
                    if rows.isEmpty {
                        CheinColor.raised
                    } else {
                        CheinPicture(week.days[index].cover).overlay(Color.black.opacity(selected ? 0.18 : 0.28))
                    }
                    Text(verbatim: "\(week.date(index))")
                        .font(.chein(.subhead, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(rows.isEmpty ? CheinColor.textSecondary : Color.white)
                        .shadow(color: .black.opacity(rows.isEmpty ? 0 : 0.8), radius: 3)
                }
                .frame(width: circleSize, height: circleSize)
                .clipShape(Circle())
                .overlay {
                    if selected {
                        Circle().strokeBorder(Color.white, lineWidth: 2).padding(-4)
                    }
                }
                .scaleEffect(selected ? 1.04 : 1)
                Text(t(U3CrewDiaryData.weekdays[index]))
                    .font(.chein(.caption, weight: selected ? .semibold : nil))
                    .foregroundStyle(selected ? Color.white : CheinColor.textSecondary)
            }
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L05PressStyle())
        .accessibilityLabel(Text(dayLabel(index)))
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func select(_ index: Int) {
        guard index != day else { return }
        rollsUp = index > day
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.86)) { day = index }
    }

    private func changeWeek(to index: Int) {
        guard groupWeeks.indices.contains(index), index != weekIndex else { return }
        weekFromLeading = index > weekIndex
        rollsUp = !weekFromLeading
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.88)) {
            weekIndex = index
            day = U3CrewDiaryData.openingDay(week, group: group, isThisWeek: index == 0)
        }
    }

    private func switchGroup(_ next: U3CrewDiaryGroup) {
        guard next != group else { return }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.86)) {
            group = next
            weekIndex = 0
            day = U3CrewDiaryData.openingDay(week, group: next, isThisWeek: true)
        }
    }

    // MARK: group pill (system Menu in the bar: Liquid Glass comes from the toolbar)

    private var groupMenu: some View {
        Menu {
            Picker(selection: Binding(get: { group }, set: { switchGroup($0) })) {
                ForEach(U3CrewDiaryGroup.allCases) { item in
                    Text(t(item.name)).tag(item)
                }
            } label: {
                Text(t(CheinCopy(zh: "群", en: "Group")))
            }
            .pickerStyle(.inline)
            if groupWeeks.count > 1 {
                Picker(selection: Binding(get: { weekIndex }, set: { changeWeek(to: $0) })) {
                    Label(t(CheinCopy(zh: "本周", en: "This week")), systemImage: "calendar").tag(0)
                    Label(t(CheinCopy(zh: "上周", en: "Last week")), systemImage: "calendar").tag(1)
                } label: {
                    Text(t(CheinCopy(zh: "哪一周", en: "Week")))
                }
                .pickerStyle(.inline)
            }
            Section {
                Button { l05.open(group.pageID) } label: {
                    Label(t(group.openTitle), systemImage: "person.2")
                }
                Button { consent = .settings } label: {
                    Label(t(CheinCopy(zh: "分享设置", en: "Sharing")), systemImage: "gearshape")
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(t(group.name)).font(.chein(.subhead, weight: .semibold))
                Image(systemName: "chevron.down").font(.chein(.caption, weight: .semibold)).accessibilityHidden(true)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, 6)
            .frame(minHeight: CheinHit.minimum)
        }
        .accessibilityLabel(Text(t(group.name)))
        .accessibilityHint(Text(t(CheinCopy(zh: "换群、换一周或打开分享设置", en: "Switch group or week, or open sharing"))))
    }

    // MARK: who went where

    private var people: some View {
        let rows = visible(day)
        return LazyVStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, entry in
                row(entry)
                    .overlay(alignment: .bottom) {
                        if index < rows.count - 1 {
                            Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 18 + avatarSize + 12)
                        }
                    }
            }
        }
        .padding(.top, 4)
        .transition(.opacity)
        .id("\(coverKey)-rows")
    }

    private func row(_ entry: U3CrewDiaryEntry) -> some View {
        HStack(spacing: 12) {
            Button { l05.open(entry.isMine ? "user-profile-self" : "user-profile") } label: {
                HStack(spacing: 12) {
                    U3CrewDiaryAvatar(name: entry.name, picture: entry.avatar, size: avatarSize)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(entry.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        Text(entry.line).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L05PressStyle())
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text(t(CheinCopy(zh: "打开主页", en: "Opens the profile"))))
            Button { openPhoto(entry) } label: {
                CheinPicture(entry.photo)
                    .frame(width: thumbSize, height: thumbSize)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .modifier(U3CrewDiaryZoomSource(id: entry.id, namespace: photoSpace))
            }
            .buttonStyle(L05PressStyle())
            .accessibilityLabel(Text(t(CheinCopy(zh: "\(entry.name)的照片", en: "\(entry.name)'s photo"))))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(CheinColor.ground)
        .modifier(U3CrewDiaryOwnEntryMenu(isMine: entry.isMine, title: t(CheinCopy(zh: "从日记删除", en: "Remove from diary"))) { remove(entry) })
    }

    private func openPhoto(_ entry: U3CrewDiaryEntry) {
        let item = U3CrewDiaryPhotoItem(id: entry.id, path: entry.photo)
        if reduceMotion {
            var quiet = Transaction()
            quiet.disablesAnimations = true
            withTransaction(quiet) { photo = item }
        } else {
            photo = item
        }
    }

    private func remove(_ entry: U3CrewDiaryEntry) {
        guard var list = weeks[group], list.indices.contains(weekIndex) else { return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.9)) {
            list[weekIndex].days[day].entries.removeAll { $0.id == entry.id }
            weeks[group] = list
        }
        l05.notice(CheinCopy(zh: "已从日记删除", en: "Removed from the diary"))
    }

    private var sharingHint: some View {
        HStack(spacing: 4) {
            Text(t(CheinCopy(zh: "你的足迹未显示", en: "Your footprints are hidden")))
                .foregroundStyle(CheinColor.textSecondary)
            Text(verbatim: "·").foregroundStyle(CheinColor.textSecondary).accessibilityHidden(true)
            Button(t(CheinCopy(zh: "分享设置", en: "Sharing"))) { consent = .settings }
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinHit.minimum)
        }
        .font(.chein(.subhead))
        .padding(.horizontal, 18)
        .padding(.top, 10)
    }

    private var emptyWeek: some View {
        VStack(spacing: 16) {
            Text(t(CheinCopy(zh: "这周还没人出门", en: "Nobody went out this week")))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
            CheinCapsuleButton(t(group.emptyAction), kind: .secondary, haptic: .light) { l05.open(group.emptyPageID) }
                .fixedSize()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .padding(.horizontal, 24)
    }

    // MARK: loading (layout first, `.redacted` placeholders)

    private var loading: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Spacer(minLength: 140)
                Text(verbatim: "老码头").font(.chein(.subhead))
                Text(verbatim: "周六").font(.cheinDisplay(52, relativeTo: .largeTitle))
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { index in
                        VStack(spacing: 6) {
                            Circle().fill(CheinColor.raised).frame(width: circleSize, height: circleSize)
                            Text(t(U3CrewDiaryData.weekdays[index])).font(.chein(.caption))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 14)
                .padding(.horizontal, -10)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity, minHeight: headerHeight, alignment: .bottomLeading)
            .background(CheinColor.surface)
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 12) {
                    Circle().fill(CheinColor.raised).frame(width: avatarSize, height: avatarSize)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: "林野").font(.chein(.body, weight: .semibold))
                        Text(verbatim: "老码头 · 盖到「老」").font(.chein(.subhead))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(CheinColor.raised).frame(width: thumbSize, height: thumbSize)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
            }
        }
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(t(CheinCopy(zh: "正在加载", en: "Loading"))))
    }
}

// MARK: - small parts

/// A round picture, or a grey circle with the first letter (no coloured letter avatars).
struct U3CrewDiaryAvatar: View {
    let name: String
    let picture: String
    let size: CGFloat

    var body: some View {
        Group {
            if picture.isEmpty {
                Text(String(name.prefix(1)))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: size, height: size)
                    .background(CheinColor.raised)
            } else {
                CheinPicture(picture).frame(width: size, height: size)
            }
        }
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// The page runs under the bar (photo to the top edge) only while the diary or its skeleton shows.
private struct U3CrewDiaryUnderBar: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        if active { content.ignoresSafeArea(edges: .top) } else { content }
    }
}

/// Long press on the player's own entry → 从日记删除 (red), also offered to VoiceOver as an action.
private struct U3CrewDiaryOwnEntryMenu: ViewModifier {
    let isMine: Bool
    let title: String
    let remove: () -> Void

    func body(content: Content) -> some View {
        if isMine {
            content
                .contextMenu {
                    Button(role: .destructive, action: remove) { Label(title, systemImage: "trash") }
                }
                .accessibilityAction(named: Text(title), remove)
        } else {
            content
        }
    }
}
