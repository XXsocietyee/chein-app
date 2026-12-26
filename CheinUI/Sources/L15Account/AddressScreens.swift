import CheinDesign
import CheinRoute
import SwiftUI

struct AddressListScreen: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var hub: AccountHub
    let state: String
    let params: [String: String]
    @State private var phase: String
    @State private var picked: String?
    @StateObject private var deck = LaneDeck()
    @State private var reloadTick = 0
    @State private var liveLoaded = false

    init(state: String, params: [String: String]) {
        self.state = state
        self.params = params
        _phase = State(initialValue: state)
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollView {
                VStack(spacing: 0) {
                    AccountLargeTitle(
                        title: C("参与人信息", "Participant info"),
                        subtitle: choosing ? C("选择本次报名的参与人", "Choose participants for this sign-up") : nil
                    )
                    if phase == "refreshing" {
                        AccountBanner(tone: .info, text: C("正在更新参与人信息…", "Updating participant info…"), busy: true)
                            .padding(.bottom, CheinRadius.s)
                    }
                    bodyContent
                }
            }
            // Participants come from the server: pull to read them again (the rows stay while reading).
            .refreshable { await liveLoad() }
            if !["signed-out", "loading", "error", "retrying"].contains(phase), !showsEmpty {
                CheinButton(hub.text(C("新增参与人信息", "Add participant info"))) {
                    hub.go(CheinLink.to("address-edit"))
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, AccountMetrics.tight)
            }
        }
        .task(id: phase) {
            guard phase == "refreshing" || phase == "retrying" else { return }
            // proto address-list bind: 正在更新 clears after 1.2 s.
            try? await Task.sleep(for: .seconds(1.2))
            if phase == "refreshing" || phase == "retrying" { phase = "normal" }
        }
        .task(id: reloadTick) { await liveLoad() }
        .onAppear {
            // Coming back from 新增 / 编辑: read the list again without the skeleton.
            if liveLoaded { reloadTick += 1 }
        }
        .modifier(LaneChrome())
        .environmentObject(deck)
        .animation(CheinMotion.push, value: phase)
    }

    /// Live participants into the page's store; does nothing without a registered provider.
    @MainActor private func liveLoad() async {
        guard let data = L15ALive.data else { return }
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        if !liveLoaded { phase = "loading" }
        let result: CheinLoad<[L15AParticipant]> = await data.participants()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let rows):
            hub.addresses = rows.map { AccountAddress(id: $0.id, name: $0.name, phone: $0.phone) }
            liveLoaded = true
            phase = "normal"
        case .empty:
            hub.addresses = []
            liveLoaded = true
            phase = "empty"
        case .loading:
            phase = "loading"
        case .failed:
            if !liveLoaded { phase = "error" } else { hub.say(C("刷新失败，请重试", "Couldn't refresh. Try again"), haptic: .warning) }
        }
    }

    private var showsEmpty: Bool {
        !["signed-out", "loading", "error", "retrying"].contains(phase) && (phase == "empty" || hub.addresses.isEmpty)
    }

    @ViewBuilder private var bodyContent: some View {
        if phase == "signed-out" {
            AccountStatus(
                systemImage: "person",
                title: C("登录后查看", "Sign in to view"),
                detail: C("登录后管理常用参与人信息", "Sign in to manage frequent participant info"),
                actionTitle: C("登录", "Sign in")
            ) { hub.go(CheinLink.to("login")) }
        } else if phase == "loading" {
            AccountSkeleton()
        } else if phase == "retrying" {
            AccountStatus(
                systemImage: "exclamationmark.triangle",
                title: C("参与人信息加载失败", "Couldn't load participant info"),
                detail: C("网络异常，请稍后重试", "Network error. Please try again later.")
            )
            AccountSpinner()
                .frame(maxWidth: .infinity)
        } else if phase == "error" {
            AccountStatus(
                systemImage: "exclamationmark.triangle",
                title: C("参与人信息加载失败", "Couldn't load participant info"),
                detail: C("网络异常，请稍后重试", "Network error. Please try again later."),
                actionTitle: C("重试", "Retry")
            ) {
                if L15ALive.data != nil { reloadTick += 1 } else { phase = "retrying" }
            }
        } else if showsEmpty {
            // proto address-list@empty: the box, a 100 pt spacer, then the .cta in the page flow.
            AccountStatus(
                systemImage: "person",
                title: C("还没有参与人", "No participants yet")
            )
            CheinButton(hub.text(C("新增参与人信息", "Add participant info"))) {
                hub.go(CheinLink.to("address-edit"))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop * 2)
        } else if phase == "normal" || phase == "refreshing" || phase == "delete-failed" {
            AccountGroup(rise: 0) {
                ForEach(Array(hub.addresses.enumerated()), id: \.element.id) { index, person in
                    row(person)
                        // proto .member-row+.member-row::before: 0.5 pt --line rule inset 16 pt on the left.
                        .overlay(alignment: .top) {
                            if index > 0 {
                                Rectangle()
                                    .fill(CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha * 1.5))
                                    .frame(height: AccountMetrics.rule / 2)
                                    // `.r5-addr+.r5-addr::before`: the rule starts under the name (74 pt).
                                    .padding(.leading, 18 + AccountMetrics.initial + 14)
                            }
                        }
                        // proto .member-row: member-in .35 s spring on every row as the list renders.
                        .accountRise(index + 1)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .offset(y: 8)).combined(with: .scale(scale: 0.98)),
                            // proto .member-row.leaving: slides 40 pt left while fading and collapsing.
                            removal: .opacity.combined(with: .offset(x: -40))
                        ))
                }
            }
            .animation(CheinMotion.push, value: hub.addresses)
            AccountFoot(text: C("报名时一键选用", "Pick one with a tap when signing up"))
        }
    }

    private func row(_ person: AccountAddress) -> some View {
        // At accessibility sizes 编辑 and 删除 stand under the name; beside it the name had two characters per line.
        AccountRowLayout.line(typeSize, spacing: 14).callAsFunction {
            Button {
                // Live, a row that is not being chosen opens 编辑: the tint alone did nothing.
                if L15ALive.data != nil, !choosing {
                    hub.go(CheinLink.to("address-edit"), params: ["id": person.id])
                    return
                }
                picked = person.id
                // Only a caller that picks (mode=participant) receives the choice; from 设置 nothing would.
                if choosing {
                    hub.say(selectedCopy(person.name), haptic: .selection)
                    hub.back()
                }
            } label: {
                HStack(spacing: 14) {
                    // `.r5-ini`: 42 pt seal disc with the name's first character in the serif face.
                    Text(String(person.name.prefix(1)))
                        .font(.cheinSerif(19, relativeTo: .body))
                        // A seal (hidden from VoiceOver): it stays inside its disc at the largest text.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(CheinPaper.onSeal)
                        .frame(width: AccountMetrics.initial, height: AccountMetrics.initial)
                        .background(CheinPaper.seal, in: Circle())
                        .accessibilityHidden(true)
                    // `.r5a .member-row .main`: 600 17 pt name over the masked 14 pt phone.
                    VStack(alignment: .leading, spacing: AccountMetrics.hair / 2) {
                        Text(person.name)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(AccountAddressList.masked(person.phone))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                            .monospacedDigit()
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(LanePressStyle())
            // The picked row is more than its tint for VoiceOver.
            .accessibilityAddTraits(picked == person.id ? .isSelected : [])
            HStack(spacing: 14) { rowActions(person) }
        }
        // `.r5a .member-row`: 64 pt rows, 14 / 18 padding.
        .padding(.vertical, AccountMetrics.hair)
        .frame(minHeight: 64)
        .padding(.leading, 18)
        .padding(.trailing, AccountMetrics.tight)
        .background(picked == person.id ? CheinColor.accent.opacity(0.14) : Color.clear)
        .animation(CheinMotion.glass, value: picked)
    }

    @ViewBuilder private func rowActions(_ person: AccountAddress) -> some View {
        Button {
            hub.go(CheinLink.to("address-edit"), params: ["id": person.id])
        } label: {
            // `.r5-ed`: plain 500 15 pt accent text, 44 pt hit.
            Text(hub.text(C("编辑", "Edit")))
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinPaper.accent)
                .fixedSize(horizontal: true, vertical: true)
                .padding(.horizontal, AccountMetrics.stackGap)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(LanePressStyle())
        .accessibilityLabel(Text("\(hub.text(C("编辑", "Edit"))) \(person.name)"))
        Button {
            delete(person)
        } label: {
            // proto .member-x: 30 pt circle at 8 % white, 14 pt glyph; 44 pt hit.
            Image(systemName: "xmark")
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(LanePressStyle())
        .accessibilityLabel(Text(hub.text(deleteName(person.name))))
    }

    /// 报名页 ?mode=participant (and the older pick=1 link) hands the row back and closes.
    private var choosing: Bool {
        params["mode"] == "participant" || params["pick"] == "1"
    }

    private func delete(_ person: AccountAddress) {
        let fail = phase == "delete-failed" ? C("网络错误，请重试", "Network error. Please try again") : nil
        deck.danger(.addressDelete(failOnce: fail) {
            await self.finishDelete(person)
        })
    }

    private func finishDelete(_ person: AccountAddress) async -> CheinCopy? {
        // The audit state fails once in the card, then removes the row the old dialog removed.
        if let data = L15ALive.data, phase != "delete-failed" {
            let result: L15AWriteResult = await data.deleteParticipant(id: person.id)
            guard result == .done else { return L15ALive.copy(result) }
        }
        withAnimation(CheinMotion.push) {
            hub.addresses.removeAll { $0.id == person.id }
        }
        if hub.addresses.isEmpty { phase = "empty" }
        return nil
    }
}

/// Phone masking shared by the participant list and form.
enum AccountAddressList {
    /// `138 **** 8001` (list) / `138****8001` (compact): an 11-digit mainland mobile keeps its first three and last
    /// four digits; anything else shows as entered.
    static func masked(_ phone: String, compact: Bool = false) -> String {
        if ParticipantPhone.region(of: phone) == .unitedStates {
            let us = ParticipantPhone.unitedStates.national(phone)
            guard us.count == 10 else { return phone }
            return compact ? "+1\(us.prefix(3))***\(us.suffix(4))" : "+1 \(us.prefix(3)) *** \(us.suffix(4))"
        }
        let digits = phone.filter(\.isNumber)
        guard digits.count == 11, digits.count == phone.count else { return phone }
        return compact ? "\(digits.prefix(3))****\(digits.suffix(4))" : "\(digits.prefix(3)) **** \(digits.suffix(4))"
    }
}

struct AddressEditScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var deck = LaneDeck()
    @StateObject private var presence = AccountPagePresence()
    let state: String
    let params: [String: String]
    @State private var phase: String
    /// Live 删除 is on its way: a second tap sends nothing.
    @State private var removing = false
    @State private var name = ""
    @State private var phone = ""
    /// The country of `phone`: a stored +1 number stays one, and a US player starts on +1.
    @State private var phoneRegion = ParticipantPhone.china
    /// 国家或地区 is asked only of a US player, or for a stored US number.
    @State private var asksCountry = false
    @State private var seeded = false
    @State private var saving = false
    /// Live 保存 is on its way. The save task starts again when the page comes back on screen; the write does not.
    @State private var sending = false
    /// The page stack when 保存 or 删除 was tapped, and whether this page has closed itself.
    @State private var openedOn: [L15Route] = []
    @State private var closed = false
    /// The server saved or deleted: nothing more is sent from this form, also when another page covers it.
    @State private var finished = false
    @State private var formNote: String?
    @State private var reloadTick = 0
    @State private var liveFailure: CheinCopy?
    @State private var relation = ""
    @State private var isDefault = false
    @State private var relationSheet = false
    /// Shows the phone error before the first blur (proto f-error / invalid, or a 保存 tap on a bad number).
    @State private var phoneFlag = false
    /// proto f-loading: the primary shows its spinner without a save running (fixture only).
    @State private var held: Bool
    @FocusState private var nameFocus: Bool
    @FocusState private var phoneFocus: Bool

    init(state: String, params: [String: String]) {
        self.state = state
        self.params = params
        _phase = State(initialValue: state)
        _held = State(initialValue: state == "f-loading")
    }

    /// proto forms-1219g address-edit 与我的关系 items.
    static let relations: [(zh: String, en: String)] = [("本人", "Myself"), ("家人", "Family"), ("朋友", "Friend"), ("同事", "Colleague")]

    /// The form's states: the page's own (normal → f-empty, edit → f-filled, invalid → f-error, submitting →
    /// f-loading in the kit map) and the kit's f-* states.
    private var showsForm: Bool {
        ["normal", "edit", "invalid", "submitting", "success", "failed", "bound-phone"].contains(phase) || phase.hasPrefix("f-")
    }

    private var editing: Bool { params["id"] != nil || state == "edit" || phase == "edit" }

    private var existing: AccountAddress? {
        let id = params["id"] ?? (editing ? "a1" : "")
        return hub.addresses.first { $0.id == id }
    }

    private var nameOK: Bool { name.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 }
    private var phoneOK: Bool { phoneRegion.isValid(phone) }
    private var complete: Bool { nameOK && phoneOK }

    private var boundPhone: Bool { phase == "bound-phone" }

    private var missing: CheinCopy {
        if !nameOK { return C("请输入姓名", "Enter a name") }
        return C("请输入正确的手机号", "Enter a valid phone number")
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav(trailing: navTrailing)
                .padding(.vertical, (CheinHit.minimum - CheinSpace.rowHeight) / 2)
            if phase == "loading" {
                AccountLargeTitle(title: heading)
                // proto address-edit@loading: two 76 pt blocks.
                AccountSkeleton(kind: .blocks(2, AccountMetrics.personRow + AccountMetrics.stackGap))
            } else if phase == "reloading" {
                AccountLargeTitle(title: heading)
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("参与人信息读取失败", "Couldn't read participant info"),
                    detail: C("网络异常，请稍后重试", "Network error. Please try again later.")
                )
                AccountSpinner()
                    .frame(maxWidth: .infinity)
            } else if phase == "error" {
                AccountLargeTitle(title: heading)
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("参与人信息暂时不可用", "Participant info is unavailable right now"),
                    detail: C("返回内容不完整，请重新加载", "Some info didn't load. Please reload"),
                    actionTitle: C("重新加载", "Reload")
                ) {
                    if L15ALive.data != nil { reloadTick += 1 } else { phase = "reloading" }
                }
            } else if phase == "offline" {
                AccountLargeTitle(title: heading)
                AccountStatus(
                    systemImage: "wifi.slash",
                    title: C("网络没连上", "Not connected to the network"),
                    actionTitle: C("重新加载", "Reload")
                ) {
                    if L15ALive.data != nil { reloadTick += 1 } else { phase = editing ? "edit" : "normal" }
                }
            } else if phase == "missing-param" {
                // State gap (account area): deleted on another device, or a stale link.
                AccountLargeTitle(title: heading)
                AccountStatus(
                    systemImage: "magnifyingglass",
                    title: C("这位参与人已不存在", "This participant no longer exists"),
                    detail: C("可能已在其他设备删除，可以重新新增", "It may have been deleted on another device. You can add it again."),
                    actionTitle: C("返回参与人列表", "Back to participants")
                ) { hub.back() }
            } else if phase == "signed-out" {
                AccountLargeTitle(title: heading)
                AccountStatus(
                    systemImage: "person",
                    title: C("登录后查看", "Sign in to view"),
                    detail: C("登录后管理常用参与人信息", "Sign in to manage frequent participant info"),
                    actionTitle: C("登录", "Sign in")
                ) { hub.go(CheinLink.to("login")) }
            } else if showsForm {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // proto forms-1219g address-edit: 参与人信息 / 报名时选用，仅主办方可见.
                        AccountLargeTitle(title: C("参与人信息", "Participant info"), subtitle: C("报名时选用，仅主办方可见", "Picked at sign-up. Only the organizer sees it"))
                        VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
                            formFields
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .padding(.bottom, CheinSpace.sectionTop)
                }
                .scrollDismissesKeyboard(.interactively)
                .cheinFormDock { saveBar }
            }
        }
        .onAppear(perform: seed)
        .onAppear { presence.appeared() }
        .onDisappear { presence.left() }
        // Answered while another page was on top: the form closes once it is back and that page's pop has ended.
        .task {
            guard finished else { return }
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard !Task.isCancelled else { return }
            close()
        }
        .task(id: reloadTick) { await liveLoad() }
        .task(id: phase) {
            if phase == "submitting", state == "submitting" {
                try? await Task.sleep(for: .seconds(1.2))
                if phase == "submitting" { phase = "success" }
            } else if phase == "reloading" {
                try? await Task.sleep(for: .seconds(AccountMetrics.settle))
                if phase == "reloading" { phase = editing ? "edit" : "normal" }
            }
        }
        .task(id: saving) {
            guard saving else { return }
            // proto saveAddr: M.busy(900) on the save pill, then the page pops.
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard saving else { return }
            if L15ALive.data != nil {
                await liveSave()
            } else {
                commitSave()
            }
        }
        .modifier(LaneChrome())
        .environmentObject(deck)
        .animation(CheinMotion.push, value: phase)
    }

    /// proto `P.fk.dock`: one white primary, disabled (muted) until the form is valid, spinner while saving.
    @ViewBuilder private var saveBar: some View {
        CheinCapsuleButton(hub.text(C("保存参与人信息", "Save participant info")), isLoading: phase == "submitting" || saving || held || finished) {
            formNote = nil
            save()
        }
        .disabled(!complete && !held && phase != "submitting")
        .accessibilityHint(Text(complete ? "" : hub.text(missing)))
    }

    /// proto address-edit help. The HTML promises 主办方在活动结束 30 天后看不到; nothing in the app or its
    /// server calls keeps that promise, so the live page leaves the sentence out (previews keep the HTML text).
    static func helpMessage(live: Bool) -> CheinCopy {
        live
            ? C("姓名和手机号只用于活动当天联系和核验。", "Name and phone are only used to reach and verify you on event day.")
            : C("姓名和手机号只用于活动当天联系和核验，主办方在活动结束 30 天后看不到。", "Name and phone are only used to reach and verify you on event day. Organizers can’t see them 30 days after the event.")
    }

    /// proto address-edit `.lt`: 编辑参与人 for an existing row, 新增参与人 otherwise.
    private var heading: CheinCopy {
        editing ? C("编辑参与人", "Edit participant") : C("新增参与人", "Add participant")
    }

    private var navTrailing: AnyView? {
        guard phase != "missing-param", phase != "signed-out" else { return nil }
        let help = MinorHelpButton(title: C("参与人信息", "Participant info"), message: Self.helpMessage(live: L15ALive.data != nil))
        // proto: the ? help belongs to the form only (loading / error / offline show just the back).
        guard showsForm else { return editing ? AnyView(AccountIconButton(systemImage: "trash.fill", label: C("删除", "Delete"), action: remove)) : nil }
        guard editing else { return AnyView(help) }
        return AnyView(HStack(spacing: AccountMetrics.tight) {
            AccountIconButton(systemImage: "trash.fill", label: C("删除", "Delete"), action: remove)
            help
        })
    }

    /// proto `P.fk` fields: 姓名 (2–20, counter), 手机号 (+86, 本机号码), 与我的关系 picker, 设为默认参与人 toggle.
    @ViewBuilder private var formFields: some View {
        CheinTextField(
            hub.text(C("姓名", "Name")),
            text: Binding(get: { name }, set: { name = String($0.prefix(20)) }),
            limit: 20,
            rule: CheinFieldRule(minLength: 2, maxLength: 20),
            error: nameErrorText.map(hub.text),
            keyboard: .name,
            focus: $nameFocus,
            // 下一项 moves on to the phone number; a bound number cannot be edited, so the keyboard closes.
            onSubmit: {
                if boundPhone { nameFocus = false } else { phoneFocus = true }
            }
        )
        if asksCountry {
            // The country field of the sign-in page: a US player may still have a mainland number.
            CheinPickerField(hub.text(C("国家或地区", "Country or region")), value: hub.text(phoneRegion.name), code: phoneRegion.dialCode) {
                nameFocus = false
                phoneFocus = false
                hub.choose(C("国家或地区", "Country or region"), ParticipantPhone.allCases.map { next in
                    AccountAction(title: next.name) { choose(next) }
                })
            }
            .cheinMenuSource()
        }
        CheinTextField(
            hub.text(C("手机号", "Phone number")),
            text: Binding(get: { phone }, set: { value in
                phone = phoneRegion.typed(value)
                phoneFlag = false
            }),
            helper: hub.text(phoneHint),
            rule: phoneRule,
            error: phoneErrorText.map(hub.text),
            prefix: phoneRegion.dialCode,
            keyboard: .phone,
            focus: $phoneFocus,
            trailing: {
                // The sample device number only exists outside the live app (iOS never hands an app its own number).
                if L15ALive.data == nil, !boundPhone, phone.isEmpty, phase != "f-filled" {
                    CheinFieldAction(hub.text(C("本机号码", "This phone")), action: useDevice)
                }
            }
        )
        .disabled(boundPhone)
        // `saveParticipant(id:name:phone:)` has no relationship or default field yet, so the live app hides both
        // rather than accept input it would drop. The sample path (previews / CheinHost) keeps the prototype form.
        if L15ALive.data == nil {
            CheinPickerField(hub.text(C("与我的关系", "Relationship")), value: relationText) {
                nameFocus = false
                relationSheet = true
            }
            .cheinSheet(isPresented: $relationSheet, kind: .tall) {
                CheinSearchSheet(
                    title: hub.text(C("与我的关系", "Relationship")),
                    options: Self.relations.map { CheinPickerOption(id: $0.zh, title: hub.text(C($0.zh, $0.en))) },
                    selectedID: relation.isEmpty ? nil : relation,
                    searchable: false
                ) { option in
                    relation = option.id
                    relationSheet = false
                }
            }
            CheinToggleField(hub.text(C("设为默认参与人", "Default participant")), subtitle: hub.text(C("报名时自动选中", "Picked automatically at sign-up")), isOn: $isDefault)
        }
        Group {
            if phase == "submitting" {
                AccountBanner(tone: .info, text: C("正在保存参与人信息 · 请勿离开本页", "Saving participant info · Don't leave this page"), busy: true)
            } else if phase == "success" {
                AccountBanner(tone: .success, text: C("参与人信息已保存", "Participant info saved"))
            } else if phase == "failed" {
                AccountBanner(
                    tone: .failure,
                    text: C("参与人信息没有保存", "Participant info wasn't saved"),
                    detail: liveFailure ?? C("网络没连上，请检查后重试", "No connection. Check your network and try again"),
                    actionTitle: C("重试保存", "Retry saving")
                ) {
                    save()
                }
            }
        }
    }

    private var relationText: String? {
        guard !relation.isEmpty else { return nil }
        let en = Self.relations.first { $0.zh == relation }?.en ?? relation
        return hub.text(C(relation, en))
    }

    private var nameErrorText: CheinCopy? {
        phase == "invalid" && !nameOK ? C("请输入姓名", "Enter a name") : nil
    }

    private var phoneRule: CheinFieldRule {
        guard phoneRegion == .unitedStates else { return CheinFieldRule(required: false, pattern: .mobile) }
        let pattern = "^\\([2-9][0-9]{2}\\) [2-9][0-9]{2}-[0-9]{4}$"
        return CheinFieldRule(required: false, pattern: .custom(pattern), message: phoneRegion.invalid)
    }

    private var phoneErrorText: CheinCopy? {
        if boundPhone || phoneOK { return nil }
        let count = phoneRegion.national(phone).count
        guard phoneFlag || count >= (phoneRegion == .china ? 11 : 10) else { return nil }
        return phoneRegion.invalid
    }

    private var phoneHint: CheinCopy {
        if boundPhone {
            return C("使用微信绑定的手机号", "Use the phone number linked to WeChat")
        }
        return C("仅用于活动当天联系", "Used only to contact you on event day")
    }

    private func choose(_ next: ParticipantPhone) {
        guard next != phoneRegion else { return }
        let digits = phoneRegion.national(phone)
        phoneRegion = next
        phone = next.typed(digits)
        phoneFlag = false
    }

    private func show(stored: String) {
        phoneRegion = ParticipantPhone.region(of: stored)
        if phoneRegion == .unitedStates { asksCountry = true }
        phone = phoneRegion.shown(stored)
    }

    private func seed() {
        guard !seeded else { return }
        seeded = true
        if L15ALive.data != nil {
            phoneRegion = ParticipantPhone.start(market: CheinRoutePrice.market())
            asksCountry = phoneRegion == .unitedStates
        }
        let sample = L15ALive.data == nil && CheinData.showsSample("address-edit")
        if phase.hasPrefix("f-") {
            // Prototype form samples: DEBUG only (`sample` is always false in Release; release sample-data gate).
            #if DEBUG
            guard sample else { return }
            // proto st.v(filled, focused): f-focused types 林 into 姓名; f-filled / f-error / f-loading are filled.
            if phase == "f-focused" {
                name = "林"
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.35))
                    nameFocus = true
                }
            } else if phase != "f-empty" {
                name = "林野"
                phone = phase == "f-error" ? "138 0000 80" : "138 0000 8001"
                relation = "本人"
                isDefault = true
                phoneFlag = phase == "f-error"
            }
            #endif
        } else if phase == "invalid" {
            name = ""
            phone = "1380000"
            phoneFlag = true
        } else if boundPhone {
            name = existing?.name ?? ""
            phone = phoneRegion.shown(AccountSample.devicePhone)
        } else if let existing {
            name = existing.name
            show(stored: existing.phone)
            relation = existing.relation
            isDefault = existing.isDefault
        }
    }

    /// Live: an edit reads the participant fresh (as the old form did); a new one needs no read.
    @MainActor private func liveLoad() async {
        guard let data = L15ALive.data else { return }
        // proto signed-out state (登录后查看) instead of jumping straight to login.
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        guard let id = params["id"], !id.isEmpty else { return }
        phase = "loading"
        let result: CheinLoad<L15AParticipant> = await data.participant(id: id)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let row):
            name = row.name
            show(stored: row.phone)
            if let saved = hub.addresses.first(where: { $0.id == id }) {
                relation = saved.relation
                isDefault = saved.isDefault
            }
            phase = "edit"
        case .loading:
            phase = "loading"
        case .empty:
            // proto missing-param: 这位参与人已不存在.
            phase = "missing-param"
        case .failed(let message):
            phase = message == "missing" ? "missing-param" : (message == "signed-out" ? "signed-out" : "error")
        }
    }

    @MainActor private func liveSave() async {
        guard let data = L15ALive.data, !sending else { return }
        sending = true
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let stored = phoneRegion.stored(phone)
        let id: String? = params["id"].flatMap { $0.isEmpty ? nil : $0 }
        liveFailure = nil
        let result: L15AWriteResult = await data.saveParticipant(id: id, name: trimmed, phone: stored)
        sending = false
        saving = false
        if result == .done {
            if isDefault { for index in hub.addresses.indices { hub.addresses[index].isDefault = false } }
            if let id, let index = hub.addresses.firstIndex(where: { $0.id == id }) {
                hub.addresses[index].name = trimmed
                hub.addresses[index].phone = stored
                hub.addresses[index].relation = relation
                hub.addresses[index].isDefault = isDefault
            }
            hub.say(C("参与人信息已保存", "Participant info saved"))
            finish()
        } else if !presence.onScreen {
            // The form is gone, so its failure card is too.
            hub.say(L15ALive.copy(result), haptic: .warning)
        } else {
            liveFailure = L15ALive.copy(result)
            phase = "failed"
            hub.pulse(.warning)
        }
    }

    private func useDevice() {
        phone = phoneRegion.shown(AccountSample.devicePhone)
        hub.say(C("已填入本机号码", "Filled in this device's number"), haptic: .selection)
    }

    private func save() {
        guard complete else {
            phoneFlag = true
            phase = "invalid"
            return
        }
        guard !saving, !removing, !finished else { return }
        openedOn = hub.stack
        saving = true
    }

    private func finish() {
        finished = true
        close()
    }

    /// Closes this page once. A system back takes the page off `hub.stack` first and off the screen only when its
    /// animation ends; an answer in between closed the participant list as well.
    private func close() {
        guard !closed, Self.closesItself(onScreen: presence.onScreen, opened: openedOn, now: hub.stack) else { return }
        closed = true
        hub.back()
    }

    static func closesItself(onScreen: Bool, opened: [L15Route], now: [L15Route]) -> Bool {
        onScreen && opened == now
    }

    private func commitSave() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = phone.filter(\.isNumber)
        if isDefault { for index in hub.addresses.indices { hub.addresses[index].isDefault = false } }
        if let id = existing?.id {
            if let index = hub.addresses.firstIndex(where: { $0.id == id }) {
                hub.addresses[index].name = trimmed
                hub.addresses[index].phone = digits
                hub.addresses[index].relation = relation
                hub.addresses[index].isDefault = isDefault
            }
        } else {
            hub.addresses.append(AccountAddress(id: UUID().uuidString, name: trimmed, phone: digits, relation: relation, isDefault: isDefault))
        }
        hub.say(C("参与人信息已保存", "Participant info saved"))
        saving = false
        finish()
    }

    private func remove() {
        if let data = L15ALive.data {
            guard let id = params["id"], !id.isEmpty, !removing, !saving, !finished else { return }
            deck.dialog(
                C("删除参与人信息？", "Delete participant info?"),
                confirm: C("删除", "Delete"),
                destructive: true
            ) {
                openedOn = hub.stack
                removing = true
                Task { @MainActor in
                    let result: L15AWriteResult = await data.deleteParticipant(id: id)
                    removing = false
                    if result == .done {
                        hub.addresses.removeAll { $0.id == id }
                        hub.say(C("已删除", "Deleted"))
                        finish()
                    } else {
                        hub.say(L15ALive.copy(result), haptic: .warning)
                    }
                }
            }
            return
        }
        let id = existing?.id ?? "a1"
        deck.dialog(
            C("删除参与人信息？", "Delete participant info?"),
            confirm: C("删除", "Delete"),
            destructive: true
        ) {
            hub.addresses.removeAll { $0.id == id }
            hub.say(C("已删除", "Deleted"))
            hub.back()
        }
    }
}

private func selectedCopy(_ name: String) -> CheinCopy {
    switch name {
    case "林野": return C("已选择 林野", "Selected Lin Ye")
    case "周小满": return C("已选择 周小满", "Selected Zhou Xiaoman")
    default: return C("已选择 \(name)", "Selected \(name)")
    }
}

private func deleteName(_ name: String) -> CheinCopy {
    switch name {
    case "林野": return C("删除林野", "Delete Lin Ye")
    case "周小满": return C("删除周小满", "Delete Zhou Xiaoman")
    default: return C("删除\(name)", "Delete \(name)")
    }
}

private struct AccountBusyBar: View {
    var destructive = false

    var body: some View {
        AccountSpinner(color: destructive ? CheinColor.destructive : CheinColor.primaryText, size: CheinRadius.m + 2)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(destructive ? CheinColor.destructive.opacity(AccountMetrics.dim) : CheinColor.primaryFill, in: Capsule())
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, AccountMetrics.tight)
    }
}

/// Three-step danger confirm from proto danger-actions.js: ask, spin in place, then a result card.
struct LaneDanger {
    var title: CheinCopy
    var line: CheinCopy?
    var consequences: [CheinCopy]
    var confirm: CheinCopy
    var doneTitle: CheinCopy
    var doneLine: CheinCopy?
    /// Shown once. The next attempt (重试) runs `run`.
    var failOnce: CheinCopy?
    /// Nil when the action finished. A copy opens the failure card instead.
    var run: @MainActor () async -> CheinCopy?

    static func addressDelete(failOnce: CheinCopy? = nil, run: @escaping @MainActor () async -> CheinCopy?) -> LaneDanger {
        LaneDanger(
            title: C("删除这条参与人信息？", "Delete this participant info?"),
            line: C("姓名和手机号只用于报名联系与到场核验，删除只影响之后报名时选用。", "Name and phone are only used for sign-up contact and check-in; deleting only affects future sign-ups."),
            consequences: [
                C("此操作不可撤销，删除后需要重新填写参与人资料", "This can't be undone; you'll need to fill in the participant info again"),
                C("已经产生的报名不会因此取消，历史报名记录仍然有效", "Existing sign-ups are not canceled; past sign-up records stay valid")
            ],
            confirm: C("删除参与人信息", "Delete participant info"),
            doneTitle: C("参与人信息已删除", "Participant info deleted"),
            doneLine: C("历史报名记录不受影响。", "Past sign-ups are not affected."),
            failOnce: failOnce,
            run: run
        )
    }

    static func logout(failOnce: CheinCopy? = nil, run: @escaping @MainActor () async -> CheinCopy?) -> LaneDanger {
        LaneDanger(
            title: C("退出当前账号？", "Sign out of this account?"),
            line: nil,
            consequences: [
                C("本机登录态清除，下次进入需要重新登录", "You'll be signed out on this device and need to sign in next time"),
                C("已购通行证、订单和券都保留在账号里，不会丢", "Passes, orders and coupons stay in your account")
            ],
            confirm: C("退出登录", "Sign out"),
            doneTitle: C("已退出", "Signed out"),
            doneLine: nil,
            failOnce: failOnce,
            run: run
        )
    }

    static func cancelDeletion(failOnce: CheinCopy? = nil, run: @escaping @MainActor () async -> CheinCopy?) -> LaneDanger {
        LaneDanger(
            title: C("撤销注销申请？", "Cancel account deletion request?"),
            line: C("撤销后账号立即恢复正常使用。", "Your account goes back to normal right away."),
            consequences: [
                C("账号恢复正常，登录与购买不受影响", "Your account is back to normal; sign-in and purchases work as usual"),
                C("之后需要注销可以再次申请", "You can apply to delete the account again later")
            ],
            confirm: C("撤销申请", "Cancel request"),
            doneTitle: C("已撤销注销申请", "Deletion request withdrawn"),
            doneLine: C("账号已恢复正常使用。", "Your account is back to normal."),
            failOnce: failOnce,
            run: run
        )
    }

    static func clearChats(run: @escaping @MainActor () async -> CheinCopy?) -> LaneDanger {
        LaneDanger(
            title: C("清除我的对话记录？", "Clear my chat history?"),
            line: C("会删除你与 AI 向导、店铺形象的全部对话记录，立即生效。", "Deletes all your chats with AI guides and shop personas, effective immediately."),
            consequences: [
                C("范围是你账号下所有 AI 对话(漫游向导和店铺形象)，不只是当前这一段", "Covers every AI chat on your account (roam guides and shop personas), not just this one"),
                C("不影响你的漫游足迹、邮票、订单等其他数据", "Your roam footprints, stamps, orders and other data are not affected"),
                C("此操作不可撤销，删除后无法恢复这些对话", "This can't be undone; deleted chats can't be recovered")
            ],
            confirm: C("清除对话记录", "Clear chat history"),
            doneTitle: C("对话记录已清除", "Chat history cleared"),
            doneLine: C("AI 对话记录已从你的账号删除，当前对话也已清空。", "AI chat history has been deleted from your account and the current chat cleared."),
            failOnce: nil,
            run: run
        )
    }
}

struct LaneItem: Identifiable {
    let id = UUID()
    let title: CheinCopy
    var destructive = false
    let action: () -> Void
}

struct LaneCard: Identifiable {
    enum Kind {
        case sheet(AnyView, CheinPresentationKind)
        case menu(CheinCopy?, [LaneItem])
        case dialog(CheinCopy, CheinCopy?, CheinCopy, CheinCopy?, Bool, () -> Void)
        case danger(LaneDanger)
    }

    let id = UUID()
    let kind: Kind
}

private struct LaneDismissKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var laneDismiss: () -> Void {
        get { self[LaneDismissKey.self] }
        set { self[LaneDismissKey.self] = newValue }
    }
}

final class LaneDeck: ObservableObject {
    @Published var layers: [LaneCard] = []

    func pop() {
        guard !layers.isEmpty else { return }
        layers.removeLast()
    }

    func close(from id: UUID) {
        guard let index = layers.firstIndex(where: { $0.id == id }) else { return }
        layers.removeSubrange(index...)
    }

    /// `.medium` for a short body (`cheinSheetBody`): the sheet is as tall as its content.
    func sheet<V: View>(_ kind: CheinPresentationKind = .tall, @ViewBuilder _ content: () -> V) {
        layers.append(LaneCard(kind: .sheet(AnyView(content()), kind)))
    }

    func menu(_ title: CheinCopy?, _ items: [LaneItem]) {
        layers.append(LaneCard(kind: .menu(title, items)))
    }

    func dialog(
        _ title: CheinCopy,
        message: CheinCopy? = nil,
        confirm: CheinCopy,
        cancel: CheinCopy? = C("取消", "Cancel"),
        destructive: Bool = false,
        action: @escaping () -> Void
    ) {
        layers.append(LaneCard(kind: .dialog(title, message, confirm, cancel, destructive, action)))
    }

    func danger(_ spec: LaneDanger) {
        layers.append(LaneCard(kind: .danger(spec)))
    }
}

struct LanePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct LaneChrome: ViewModifier {
    /// Back and edge swipe are the system navigation's (UI-STANDARD §4.1); this only hosts the lane's sheets.
    func body(content: Content) -> some View {
        // QA-152: one view identity whatever the deck holds (no branch swap), so a popup host is never torn down mid-present.
        content.overlay { LaneLevel() }
    }
}

/// `deck.layers` as native presentations, each from inside the sheet below it.
private struct LaneLevel: View {
    var depth = 0
    @EnvironmentObject private var deck: LaneDeck
    @EnvironmentObject private var hub: AccountHub

    var body: some View {
        if depth < deck.layers.count {
            let card = deck.layers[depth]
            Group {
                switch card.kind {
                case .sheet(let view, let kind):
                    CheinSheetHost(kind: kind, onClose: { deck.close(from: card.id) }) {
                        LaneCloser { CheinSheetRoot { view } }
                            .overlay { next }
                            .environmentObject(deck)
                            .environmentObject(hub)
                    }
                case .menu(let title, let items):
                    CheinActionsHost(
                        title.map(hub.text),
                        actions: items.map { item in
                            CheinPopupAction(hub.text(item.title), role: item.destructive ? .destructive : .standard) {
                                deck.close(from: card.id)
                                item.action()
                            }
                        },
                        cancel: hub.text(C("取消", "Cancel")),
                        onClose: { deck.close(from: card.id) }
                    )
                    next
                case .dialog(let title, let message, let confirm, let cancel, let destructive, let action):
                    CheinAlertHost(
                        hub.text(title),
                        message: message.map(hub.text),
                        actions: [
                            CheinPopupAction(hub.text(confirm), role: destructive ? .destructive : .standard) {
                                deck.close(from: card.id)
                                action()
                            }
                        ],
                        cancel: cancel.map(hub.text),
                        showsCancel: cancel != nil,
                        onClose: { deck.close(from: card.id) }
                    )
                    next
                case .danger(let spec):
                    CheinSheetHost(kind: .medium, onClose: { deck.close(from: card.id) }) {
                        LaneDangerPanel(spec: spec)
                            .overlay { next }
                            .environmentObject(deck)
                            .environmentObject(hub)
                    }
                }
            }
            .id(card.id)
        }
    }

    private var next: some View {
        LaneLevel(depth: depth + 1)
    }
}

private struct LaneCloser<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        content().environment(\.laneDismiss, { dismiss() })
    }
}

private struct LaneDangerPanel: View {
    @EnvironmentObject private var deck: LaneDeck
    @EnvironmentObject private var hub: AccountHub
    let spec: LaneDanger
    @State private var step = "ask"
    @State private var failLine: CheinCopy?
    @State private var problem: CheinCopy?
    @State private var shown = false
    @State private var material = false
    @State private var closing = false
    @State private var generation = 0

    var body: some View {
        Group {
            if step == "done" {
                doneCard
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, CheinSpace.side)
            } else if step == "failed" {
                failedCard
            } else {
                askCard
            }
        }
        .padding(.horizontal, step == "done" ? CheinSpace.side : CheinSpace.sectionTop)
        .scaleEffect(shown ? 1 : (step == "done" ? 0.96 : 1.08))
        .opacity(material ? 1 : 0)
        .animation(CheinMotion.pop, value: step)
        .onAppear {
            failLine = spec.failOnce
            withAnimation(CheinMotion.glass) { material = true }
            withAnimation(CheinMotion.pop) { shown = true }
        }
        .onDisappear { closing = true }
    }

    private var askCard: some View {
        VStack(spacing: CheinSpace.side) {
            Text(hub.text(spec.title))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let line = spec.line, !hub.text(line).isEmpty {
                Text(hub.text(line))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: AccountMetrics.tight) {
                ForEach(spec.consequences.indices, id: \.self) { index in
                    let line = spec.consequences[index]
                    let warn = hub.text(line).contains("不可撤销") || line.zh.contains("不可撤销")
                    HStack(alignment: .top, spacing: AccountMetrics.tight) {
                        Circle()
                            .fill(warn ? CheinColor.destructive : CheinColor.textSecondary)
                            .frame(width: 6, height: 6)
                            .padding(.top, AccountMetrics.stackGap)
                        Text(hub.text(line))
                            .font(.chein(.footnote))
                            .foregroundStyle(warn ? CheinColor.destructive : CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            HStack(spacing: CheinSpace.side) {
                Button {
                    dismiss()
                } label: {
                    Text(hub.text(C("取消", "Cancel")))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .opacity(step == "working" ? AccountMetrics.dim : 1)
                }
                .buttonStyle(LanePressStyle())
                .disabled(step == "working")
                Button(action: begin) {
                    HStack(spacing: AccountMetrics.hair) {
                        if step == "working" {
                            AccountSpinner(color: CheinColor.destructive, size: CheinRadius.m)
                        }
                        Text(hub.text(step == "working" ? C("处理中…", "Processing…") : spec.confirm))
                            .font(.chein(.body, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.destructive)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .background(CheinColor.destructive.opacity(0.16), in: Capsule())
                }
                .buttonStyle(LanePressStyle())
                .disabled(step == "working")
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
    }

    private var failedCard: some View {
        VStack(spacing: CheinSpace.side) {
            Text(hub.text(C("没能完成", "Couldn't finish")))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let problem {
                Text(hub.text(problem))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: CheinSpace.side) {
                Button(action: begin) {
                    Text(hub.text(C("重试", "Retry")))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.destructive)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(CheinColor.destructive.opacity(0.16), in: Capsule())
                }
                .buttonStyle(LanePressStyle())
                Button {
                    dismiss()
                } label: {
                    Text(hub.text(C("先不弄了", "Not now")))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(LanePressStyle())
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
    }

    private var doneCard: some View {
        VStack(spacing: AccountMetrics.tight) {
            Image(systemName: "checkmark.circle.fill")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.success)
                .accessibilityHidden(true)
            Text(hub.text(spec.doneTitle))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let doneLine = spec.doneLine, !hub.text(doneLine).isEmpty {
                Text(hub.text(doneLine))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
    }

    private func begin() {
        guard step != "working" else { return }
        step = "working"
        generation += 1
        let token = generation
        Task { @MainActor in
            let started = Date()
            let failure: CheinCopy?
            if let staged = failLine {
                failure = staged
                failLine = nil
            } else {
                failure = await spec.run()
            }
            let remain = AccountMetrics.busy - Date().timeIntervalSince(started)
            if remain > 0 {
                try? await Task.sleep(for: .seconds(remain))
            }
            guard token == generation, !closing else { return }
            if let failure {
                problem = failure
                step = "failed"
                hub.pulse(.error)
                return
            }
            step = "done"
            hub.pulse(.success)
            try? await Task.sleep(for: .seconds(1.2))
            guard token == generation, step == "done", !closing else { return }
            dismiss()
        }
    }

    private func dismiss() {
        guard !closing else { return }
        closing = true
        withAnimation(CheinMotion.glass) { material = false }
        withAnimation(CheinMotion.pop) { shown = false } completion: {
            deck.pop()
        }
    }
}
