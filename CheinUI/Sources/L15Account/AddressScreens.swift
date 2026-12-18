import CheinDesign
import CheinRoute
import SwiftUI

struct AddressListScreen: View {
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
                AccountLargeTitle(
                    title: C("参与人信息", "Attendee info"),
                    subtitle: choosing ? C("选择本次报名的参与人", "Choose participants for this sign-up") : nil
                )
                if phase == "refreshing" {
                    AccountBanner(tone: .info, text: C("正在更新参与人信息…", "Updating participant info…"), busy: true)
                }
                bodyContent
            }
            if !["signed-out", "loading", "error", "retrying"].contains(phase) {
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
            if !liveLoaded { phase = "error" }
        }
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
                title: C("参与人信息加载失败", "Couldn't load attendee info"),
                detail: C("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment.")
            )
            AccountSpinner()
                .frame(maxWidth: .infinity)
        } else if phase == "error" {
            AccountStatus(
                systemImage: "exclamationmark.triangle",
                title: C("参与人信息加载失败", "Couldn't load attendee info"),
                detail: C("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
                actionTitle: C("重试", "Retry")
            ) {
                if L15ALive.data != nil { reloadTick += 1 } else { phase = "retrying" }
            }
        } else if phase == "empty" || hub.addresses.isEmpty {
            AccountStatus(
                systemImage: "person",
                title: C("还没有参与人信息", "No participant info yet"),
                detail: C("添加后，报名时一键填入", "Once added, fill it in with one tap when signing up")
            )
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
                                    .padding(.leading, CheinSpace.side)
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
            AccountFoot(text: C("报名活动时可直接选择，手机号仅用于活动联系", "Choose one when signing up. Phone number is only used for event contact"))
        }
    }

    private func row(_ person: AccountAddress) -> some View {
        HStack(spacing: AccountMetrics.tight) {
            Button {
                picked = person.id
                hub.say(selectedCopy(person.name), haptic: .selection)
                if choosing { hub.back() }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: AccountMetrics.tight) {
                    // proto .member-row .main b: 500 15 pt name, the phone 15 pt --ink2 10 pt after it.
                    Text(person.name)
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(person.phone)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(LanePressStyle())
            Button {
                hub.go(CheinLink.to("address-edit"), params: ["id": person.id])
            } label: {
                // proto .btn.secondary.small: 36 pt pill, 16 pt sides, 600 13 pt, 8 % white with a 0.5 pt 14 % rim; 44 pt hit.
                Text(hub.text(C("编辑", "Edit")))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: true, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.sectionTop + AccountMetrics.tight / 2)
                    .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                    .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: AccountMetrics.rule / 2))
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(LanePressStyle())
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
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .background(picked == person.id ? CheinColor.accent.opacity(0.14) : Color.clear)
        .animation(CheinMotion.glass, value: picked)
    }

    /// 报名页 ?mode=participant (and the older pick=1 link) hands the row back and closes.
    private var choosing: Bool {
        params["mode"] == "participant" || params["pick"] == "1"
    }

    private func delete(_ person: AccountAddress) {
        let fail = phase == "delete-failed" ? C("网络错误，请重试", "Network error, please try again") : nil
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

struct AddressEditScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var deck = LaneDeck()
    let state: String
    let params: [String: String]
    @State private var phase: String
    @State private var name = ""
    @State private var phone = ""
    @State private var seeded = false
    @State private var saving = false
    @State private var formNote: String?
    @State private var reloadTick = 0
    @State private var liveFailure: CheinCopy?

    init(state: String, params: [String: String]) {
        self.state = state
        self.params = params
        _phase = State(initialValue: state)
    }

    private var editing: Bool { params["id"] != nil || state == "edit" || phase == "edit" }

    private var existing: AccountAddress? {
        let id = params["id"] ?? (editing ? "a1" : "")
        return hub.addresses.first { $0.id == id }
    }

    private var nameOK: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var phoneOK: Bool { AccountSample.validMobile(phone) }
    private var complete: Bool { nameOK && phoneOK }

    private var boundPhone: Bool { phase == "bound-phone" }

    private var missing: CheinCopy {
        if !nameOK { return C("请输入姓名", "Enter a name") }
        return C("请输入正确的手机号", "Enter a valid phone number")
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav(trailing: editing && phase != "missing-param" && phase != "signed-out" ? AnyView(AccountIconButton(systemImage: "trash.fill", label: C("删除", "Delete"), action: remove)) : nil)
                .padding(.vertical, (CheinHit.minimum - CheinSpace.rowHeight) / 2)
            if phase == "loading" {
                AccountLargeTitle(title: heading)
                AccountSkeleton(rows: 2)
            } else if phase == "reloading" {
                AccountLargeTitle(title: heading)
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("参与人信息读取失败", "Couldn't read attendee info"),
                    detail: C("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment.")
                )
                AccountSpinner()
                    .frame(maxWidth: .infinity)
            } else if phase == "error" {
                AccountLargeTitle(title: heading)
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("参与人信息暂时不可用", "Participant info is unavailable right now"),
                    detail: C("返回内容不完整，请重新加载", "The response was incomplete, please reload"),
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
            } else if phase == "normal" || phase == "edit" || phase == "invalid" || phase == "submitting" || phase == "success" || phase == "failed" || phase == "bound-phone" {
                ScrollView {
                    AccountLargeTitle(title: heading)
                        .padding(.bottom, -AccountMetrics.hair)
                    ParticipantField(
                        title: C("姓名", "Name"),
                        placeholder: C("输入姓名", "Enter your name"),
                        text: $name,
                        hint: phase == "invalid" && !nameOK ? C("请输入姓名", "Enter a name") : C("", ""),
                        error: nameError,
                        limit: 20,
                        focusEmptyHint: C("请输入姓名", "Enter a name")
                    )
                    ParticipantField(
                        title: C("手机号", "Phone number"),
                        placeholder: C("输入手机号", "Enter a phone number"),
                        text: $phone,
                        hint: phoneHint,
                        error: phoneError,
                        limit: 11,
                        phone: true,
                        locked: boundPhone
                    )
                    if L15ALive.data == nil && !boundPhone {
                    AccountGroup(rise: 1) {
                        AccountDetailCell(
                            title: C("使用本机号码", "Use this device's number"),
                            subtitle: C("138****8001", "138****8001"),
                            systemImage: "iphone.gen3",
                            action: useDevice
                        )
                        .padding(.vertical, AccountMetrics.stackGap)
                    }
                    .padding(.bottom, CheinSpace.side)
                    }
                    Group {
                        if phase == "submitting" {
                            AccountBanner(tone: .info, text: C("正在保存参与人信息 · 请勿离开本页", "Saving participant info · Don't leave this page"), busy: true)
                        } else if phase == "success" {
                            AccountBanner(tone: .success, text: C("参与人信息已保存", "Attendee info saved"))
                        } else if phase == "failed" {
                            AccountBanner(
                                tone: .failure,
                                text: C("参与人信息没有保存", "Attendee info wasn't saved"),
                                detail: liveFailure ?? C("网络没连上，请检查后重试", "No connection, check your network and retry"),
                                actionTitle: C("重试保存", "Retry saving")
                            ) {
                                save()
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    // account.js has a 100 pt spacer, then 18 pt of padding above the CTA.
                    saveBar
                        .padding(.top, 100 + AccountMetrics.stackGap)
                }
            }
        }
        .onAppear(perform: seed)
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

    @ViewBuilder private var saveBar: some View {
        if phase == "submitting" || saving {
            AccountBusyBar()
        } else {
            VStack(alignment: .leading, spacing: AccountMetrics.tight) {
                CheinButton(hub.text(C("保存参与人信息", "Save participant info"))) {
                    if complete {
                        formNote = nil
                        save()
                    } else {
                        formNote = hub.text(missing)
                        hub.pulse(.warning)
                    }
                }
                .opacity(complete ? 1 : AccountMetrics.dim)
                if let formNote {
                    Text(formNote)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, AccountMetrics.tight)
        }
    }

    private var heading: CheinCopy {
        editing ? C("编辑参与人", "Edit participants") : C("新增参与人", "Add participant")
    }

    private var nameError: Bool {
        if phase == "invalid" && !nameOK { return true }
        return name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !name.isEmpty
    }

    private var phoneError: Bool {
        if boundPhone { return false }
        let count = phone.filter(\.isNumber).count
        if count >= 11 && !phoneOK { return true }
        return phase == "invalid" && !phoneOK
    }

    private var phoneHint: CheinCopy {
        if boundPhone {
            return C("使用微信绑定的手机号", "Use the phone number linked to WeChat")
        }
        let count = phone.filter(\.isNumber).count
        if (count >= 11 && !phoneOK) || (phase == "invalid" && !phoneOK) {
            return C("请输入正确的手机号", "Enter a valid phone number")
        }
        return C("仅用于活动当天联系", "Used only to contact you on the event day")
    }

    private func seed() {
        guard !seeded else { return }
        seeded = true
        if phase == "invalid" {
            name = ""
            phone = "1380000"
        } else if boundPhone {
            name = existing?.name ?? ""
            phone = AccountSample.devicePhone
        } else if let existing {
            name = existing.name
            phone = existing.phone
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
            phone = row.phone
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
        guard let data = L15ALive.data else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = phone.filter(\.isNumber)
        let id: String? = params["id"].flatMap { $0.isEmpty ? nil : $0 }
        liveFailure = nil
        let result: L15AWriteResult = await data.saveParticipant(id: id, name: trimmed, phone: digits)
        saving = false
        if result == .done {
            if let id, let index = hub.addresses.firstIndex(where: { $0.id == id }) {
                hub.addresses[index].name = trimmed
                hub.addresses[index].phone = digits
            }
            hub.say(C("参与人信息已保存", "Attendee info saved"))
            hub.back()
        } else {
            liveFailure = L15ALive.copy(result)
            phase = "failed"
            hub.pulse(.warning)
        }
    }

    private func useDevice() {
        phone = AccountSample.devicePhone
        hub.say(C("已填入本机号码", "Filled in this device's number"), haptic: .selection)
    }

    private func save() {
        guard complete else {
            phase = "invalid"
            return
        }
        guard !saving else { return }
        saving = true
    }

    private func commitSave() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = phone.filter(\.isNumber)
        if let id = existing?.id {
            if let index = hub.addresses.firstIndex(where: { $0.id == id }) {
                hub.addresses[index].name = trimmed
                hub.addresses[index].phone = digits
            }
        } else {
            hub.addresses.append(AccountAddress(id: UUID().uuidString, name: trimmed, phone: digits))
        }
        hub.say(C("参与人信息已保存", "Attendee info saved"))
        hub.back()
    }

    private func remove() {
        if let data = L15ALive.data {
            guard let id = params["id"], !id.isEmpty else { return }
            deck.dialog(
                C("删除参与人信息？", "Delete attendee info?"),
                confirm: C("删除", "Delete"),
                destructive: true
            ) {
                Task { @MainActor in
                    let result: L15AWriteResult = await data.deleteParticipant(id: id)
                    if result == .done {
                        hub.addresses.removeAll { $0.id == id }
                        hub.say(C("已删除", "Deleted"))
                        hub.back()
                    } else {
                        hub.say(L15ALive.copy(result), haptic: .warning)
                    }
                }
            }
            return
        }
        let id = existing?.id ?? "a1"
        deck.dialog(
            C("删除参与人信息？", "Delete attendee info?"),
            confirm: C("删除", "Delete"),
            destructive: true
        ) {
            hub.addresses.removeAll { $0.id == id }
            hub.say(C("已删除", "Deleted"))
            hub.back()
        }
    }
}

private struct ParticipantField: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    let placeholder: CheinCopy
    @Binding var text: String
    let hint: CheinCopy
    let error: Bool
    let limit: Int
    var phone = false
    var locked = false
    var focusEmptyHint: CheinCopy?
    @FocusState private var focused: Bool

    private var shownHint: CheinCopy {
        if let focusEmptyHint, focused, text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return focusEmptyHint
        }
        return hint
    }

    /// proto .field (final zz override): the label floats inside the 62 pt, 22 pt-corner field at 18/10,
    /// the value sits on 30/18/12 padding; focus lifts the fill, an error tints it red; the hint is 12 pt, 8/6 out.
    var body: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.hair) {
            VStack(alignment: .leading, spacing: AccountMetrics.stackGap) {
                HStack(spacing: 2) {
                    Text(hub.text(title))
                        .font(.chein(.caption, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.72))
                    Text("*")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.destructive)
                }
                .padding(.leading, CheinRadius.card - 4)
                .padding(.top, CheinRadius.s - 2)
                .allowsHitTesting(false)
                Group {
                    if locked {
                        Text(text.isEmpty ? hub.text(placeholder) : text)
                            .font(.chein(.body))
                            .foregroundStyle(text.isEmpty ? CheinColor.textSecondary : CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        TextField(hub.text(placeholder), text: $text, prompt: Text(hub.text(placeholder)).foregroundColor(CheinColor.textSecondary))
                            .focused($focused)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            #if os(iOS)
                            .keyboardType(phone ? .phonePad : .default)
                            .textContentType(phone ? UITextContentType.telephoneNumber : UITextContentType.name)
                            #endif
                            .onChange(of: text) { _, newValue in
                                if newValue.count > limit {
                                    text = String(newValue.prefix(limit))
                                }
                            }
                    }
                }
                .padding(.bottom, CheinRadius.s)
                .padding(.horizontal, CheinRadius.card - 4)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + 4, alignment: .topLeading)
            .background(fill, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
            .onTapGesture { if !locked { focused = true } }
            .animation(CheinMotion.glass, value: focused)
            .animation(CheinMotion.glass, value: error)
            if !hub.text(shownHint).isEmpty {
                Text(hub.text(shownHint))
                    .font(.chein(.caption))
                    .foregroundStyle(error ? CheinColor.destructive : CheinColor.textPrimary.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, AccountMetrics.stackGap)
                    .contentTransition(.opacity)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, hub.text(shownHint).isEmpty ? CheinSpace.titleToContent : CheinSpace.side)
    }

    private var fill: Color {
        if error { return CheinColor.destructive.opacity(0.2) }
        return focused ? CheinColor.textPrimary.opacity(0.14) : CheinColor.surface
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
            title: C("删除这条参与人信息？", "Delete this participant?"),
            line: C("姓名和手机号只用于报名联系与到场核验，删除只影响之后报名时选用。", "Name and phone are only used for sign-up contact and check-in; deleting only affects future sign-ups."),
            consequences: [
                C("此操作不可撤销，删除后需要重新填写参与人资料", "This can't be undone; you'll need to fill in the participant again"),
                C("已经产生的报名不会因此取消，历史报名记录仍然有效", "Existing sign-ups are not cancelled; past sign-up records stay valid")
            ],
            confirm: C("删除参与人信息", "Delete participant"),
            doneTitle: C("参与人信息已删除", "Participant deleted"),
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
        case sheet(AnyView)
        case menu(CheinCopy?, [LaneItem])
        case dialog(CheinCopy, CheinCopy?, CheinCopy, CheinCopy?, Bool, () -> Void)
        case danger(LaneDanger)
    }

    let id = UUID()
    let kind: Kind
}

struct LaneDragHooks {
    var changed: (CGFloat) -> Void = { _ in }
    var ended: (CGFloat, CGFloat) -> Void = { _, _ in }
}

private struct LaneDragKey: EnvironmentKey {
    static let defaultValue = LaneDragHooks()
}

private struct LaneDismissKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var laneDrag: LaneDragHooks {
        get { self[LaneDragKey.self] }
        set { self[LaneDragKey.self] = newValue }
    }

    var laneDismiss: () -> Void {
        get { self[LaneDismissKey.self] }
        set { self[LaneDismissKey.self] = newValue }
    }
}

final class LaneDeck: ObservableObject {
    @Published var layers: [LaneCard] = []
    @Published var drag: CGFloat = 0
    @Published var sheetHeight: CGFloat = 1
    @Published var cover: CGFloat = 0
    @Published var closeToken = 0

    func pop() {
        guard !layers.isEmpty else { return }
        layers.removeLast()
        drag = 0
        cover = layers.isEmpty ? 0 : 1
    }

    func requestClose() {
        closeToken += 1
    }

    func sheet<V: View>(@ViewBuilder _ content: () -> V) {
        if layers.isEmpty { cover = 0 }
        layers.append(LaneCard(kind: .sheet(AnyView(content()))))
    }

    func menu(_ title: CheinCopy?, _ items: [LaneItem]) {
        cover = 1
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
        cover = 1
        layers.append(LaneCard(kind: .dialog(title, message, confirm, cancel, destructive, action)))
    }

    func danger(_ spec: LaneDanger) {
        cover = 1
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
    @EnvironmentObject private var deck: LaneDeck
    @EnvironmentObject private var hub: AccountHub
    @State private var swipe: CGFloat = 0
    @State private var swipeOrigin: CGFloat = 0
    @State private var edge = false
    @State private var snapArmed = false

    func body(content: Content) -> some View {
        let base = content
            .offset(x: swipe)
            .overlay { stage }
        return Group {
            if deck.layers.isEmpty {
                base.simultaneousGesture(backSwipe)
            } else {
                base
            }
        }
    }

    private var stage: some View {
        ZStack {
            if !deck.layers.isEmpty {
                Color.black
                    .opacity(AccountMetrics.scrim * deck.cover)
                    .ignoresSafeArea()
                    .onTapGesture { deck.requestClose() }
            }
            ForEach(Array(deck.layers.enumerated()), id: \.element.id) { index, card in
                let behind = index < deck.layers.count - 1
                switch card.kind {
                case .sheet(let view):
                    LaneSheetPanel(behind: behind) { view }
                        .scaleEffect(behind ? 0.92 : 1, anchor: .bottom)
                        .animation(CheinMotion.sheet, value: behind)
                case .menu(let title, let items):
                    if !behind { LaneMenuPanel(title: title, items: items) }
                case .dialog(let title, let message, let confirm, let cancel, let destructive, let action):
                    if !behind {
                        LaneDialogPanel(
                            title: title,
                            message: message,
                            confirm: confirm,
                            cancel: cancel,
                            destructive: destructive,
                            action: action
                        )
                    }
                case .danger(let spec):
                    if !behind { LaneDangerPanel(spec: spec) }
                }
            }
        }
    }

    private var backSwipe: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .local)
            .onChanged { value in
                guard !hub.stack.isEmpty else { return }
                if !edge {
                    guard value.startLocation.x < 24, abs(value.translation.width) > abs(value.translation.height) else { return }
                    edge = true
                    swipeOrigin = swipe
                }
                let raw = swipeOrigin + value.translation.width
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    swipe = L15Feel.resist(raw, range: 0...CGFloat.greatestFiniteMagnitude)
                }
                let width = max(value.startLocation.x + abs(value.translation.width), 1)
                let inZone = raw > width * 0.5
                if inZone, snapArmed == false {
                    snapArmed = true
                    hub.pulse(.selection)
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                defer { edge = false }
                guard edge else { return }
                let width = max(value.startLocation.x + abs(value.translation.width), 1)
                let projected = swipeOrigin + value.predictedEndTranslation.width
                let velocity = value.velocity.width
                if projected > width * 0.5 {
                    let armed = snapArmed
                    snapArmed = false
                    let motion = velocity == 0 ? CheinMotion.swipeBackFinish : L15Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)
                    withAnimation(motion) {
                        swipe = width
                    } completion: {
                        swipe = 0
                        hub.back(haptic: !armed)
                    }
                } else {
                    snapArmed = false
                    let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L15Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                    withAnimation(motion) { swipe = 0 }
                }
            }
    }
}

private struct LaneSheetPanel<Content: View>: View {
    @EnvironmentObject private var deck: LaneDeck
    @EnvironmentObject private var hub: AccountHub
    var behind: Bool
    @ViewBuilder var content: () -> Content
    @State private var shown = false
    @State private var material = false
    @State private var closing = false
    @State private var height: CGFloat = 1
    @State private var tracking = false
    @State private var dragOrigin: CGFloat = 0
    @State private var snapArmed = false
    @State private var closeToken = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear
                .allowsHitTesting(false)
            VStack(spacing: 0) {
                Capsule()
                    .fill(CheinColor.textTertiary)
                    .frame(width: CheinSpace.cta, height: AccountMetrics.hair)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                    .gesture(drag)
                content()
            }
            .frame(maxWidth: .infinity, maxHeight: max(height, 1), alignment: .top)
            .background(.ultraThinMaterial, in: UnevenRoundedRectangle(topLeadingRadius: CheinRadius.sheet, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: CheinRadius.sheet))
            .offset(y: (shown ? 0 : max(height, 1)) + (behind ? 0 : deck.drag))
            .opacity(material ? 1 : 0)
            .environment(\.laneDrag, LaneDragHooks(
                changed: { value in
                    track(value)
                },
                ended: { predicted, velocity in
                    settle(predicted: predicted, velocity: velocity)
                }
            ))
            .environment(\.laneDismiss, { close() })
            .onChange(of: deck.closeToken) { _, _ in
                if !behind { close() }
            }
        }
        .background {
            GeometryReader { geo in
                Color.clear
                    .allowsHitTesting(false)
                    .onAppear { adopt(geo.size.height) }
                    .onChange(of: geo.size.height) { _, newValue in adopt(newValue) }
            }
            .allowsHitTesting(false)
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private func adopt(_ screen: CGFloat) {
        guard screen > 1 else { return }
        let panel = min(screen * 0.92, screen)
        height = panel
        deck.sheetHeight = panel
        guard !shown, !closing else { return }
        withAnimation(CheinMotion.glass) { material = true }
        if behind {
            shown = true
            return
        }
        withAnimation(CheinMotion.sheet) {
            shown = true
            deck.cover = 1
        }
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                guard !behind else { return }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { track(value.translation.height) }
            }
            .onEnded { value in
                settle(predicted: value.predictedEndTranslation.height, velocity: value.velocity.height)
            }
    }

    private func track(_ translation: CGFloat) {
        guard !behind else { return }
        if tracking == false {
            tracking = true
            dragOrigin = deck.drag
            if closing {
                closeToken += 1
                closing = false
                shown = true
                material = true
            }
        }
        let raw = dragOrigin + translation
        deck.drag = L15Feel.resist(raw, range: 0...CGFloat.greatestFiniteMagnitude)
        deck.cover = max(0, 1 - max(0, deck.drag) / max(height, 1))
        let inZone = raw > height * 0.5
        if inZone, snapArmed == false {
            snapArmed = true
            hub.pulse(.light)
        } else if inZone == false {
            snapArmed = false
        }
    }

    private func settle(predicted: CGFloat, velocity: CGFloat) {
        guard !behind else { return }
        let origin = tracking ? dragOrigin : deck.drag
        tracking = false
        let limit = height * 0.5
        if origin + predicted > limit {
            let armed = snapArmed
            snapArmed = false
            if armed == false { hub.pulse(.light) }
            close(velocity: velocity)
        } else {
            snapArmed = false
            let motion = velocity == 0 ? CheinMotion.sheet : L15Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
            withAnimation(motion) {
                deck.drag = 0
                deck.cover = 1
            }
        }
    }

    private func close(velocity: CGFloat = 0) {
        closeToken += 1
        let token = closeToken
        closing = true
        let uncovered = deck.layers.count <= 1
        let motion = velocity == 0 ? CheinMotion.sheet : L15Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
        withAnimation(CheinMotion.glass) { material = false }
        withAnimation(motion) {
            shown = false
            deck.drag = 0
            if uncovered { deck.cover = 0 }
        } completion: {
            guard token == closeToken else { return }
            deck.pop()
        }
    }
}

struct LaneSheetTitle: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.laneDrag) private var drag
    @Environment(\.laneDismiss) private var dismiss
    let title: CheinCopy

    var body: some View {
        HStack(spacing: CheinSpace.side) {
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(LanePressStyle())
            .accessibilityLabel(Text(hub.text(C("关闭", "Close"))))
            .accessibilityIdentifier("sheet.close")
            Text(hub.text(title))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
        .contentShape(Rectangle())
        .gesture(
            DragGesture()
                .onChanged { value in
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) { drag.changed(value.translation.height) }
                }
                .onEnded { value in
                    drag.ended(value.predictedEndTranslation.height, value.velocity.height)
                }
        )
    }
}

private struct LaneMenuPanel: View {
    @EnvironmentObject private var deck: LaneDeck
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy?
    let items: [LaneItem]
    @State private var shown = false
    @State private var material = false
    @State private var closing = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { dismissMenu() }
            VStack(spacing: AccountMetrics.tight) {
                if let title {
                    Text(hub.text(title))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                ForEach(items) { item in
                    Button {
                        dismissMenu(item.action)
                    } label: {
                        Text(hub.text(item.title))
                            .font(.chein(.body))
                            .foregroundStyle(item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(LanePressStyle())
                }
                Button {
                    dismissMenu()
                } label: {
                    Text(hub.text(C("取消", "Cancel")))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(LanePressStyle())
            }
            .padding(CheinSpace.side)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
            .scaleEffect(shown ? 1 : 0.92, anchor: .bottom)
            .opacity(material ? 1 : 0)
        }
        .onAppear {
            withAnimation(CheinMotion.glass) { material = true }
            withAnimation(CheinMotion.pop) { shown = true }
        }
        .onChange(of: deck.closeToken) { _, _ in dismissMenu() }
    }

    private func dismissMenu(_ action: (() -> Void)? = nil) {
        guard !closing else { return }
        closing = true
        withAnimation(CheinMotion.glass) { material = false }
        withAnimation(CheinMotion.pop) { shown = false } completion: {
            deck.pop()
            action?()
        }
    }
}

private struct LaneDialogPanel: View {
    @EnvironmentObject private var deck: LaneDeck
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    let message: CheinCopy?
    let confirm: CheinCopy
    let cancel: CheinCopy?
    let destructive: Bool
    let action: () -> Void
    @State private var shown = false
    @State private var material = false
    @State private var closing = false

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Text(hub.text(title))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let message {
                Text(hub.text(message))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: CheinSpace.side) {
                if let cancel {
                    Button {
                        dismissDialog()
                    } label: {
                        Text(hub.text(cancel))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(LanePressStyle())
                }
                Button {
                    dismissDialog(action)
                } label: {
                    Text(hub.text(confirm))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(LanePressStyle())
            }
        }
        .padding(CheinSpace.side)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, CheinSpace.sectionTop)
        .scaleEffect(shown ? 1 : 1.08)
        .opacity(material ? 1 : 0)
        .onAppear {
            withAnimation(CheinMotion.glass) { material = true }
            withAnimation(CheinMotion.pop) { shown = true }
        }
        .onChange(of: deck.closeToken) { _, _ in dismissDialog() }
    }

    private func dismissDialog(_ action: (() -> Void)? = nil) {
        guard !closing else { return }
        closing = true
        withAnimation(CheinMotion.glass) { material = false }
        withAnimation(CheinMotion.pop) { shown = false } completion: {
            deck.pop()
            action?()
        }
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
        .onChange(of: deck.closeToken) { _, _ in
            if step != "working" { dismiss() }
        }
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
                            AccountSpinner(color: Color.white, size: CheinRadius.m)
                        }
                        Text(hub.text(step == "working" ? C("处理中…", "Processing…") : spec.confirm))
                            .font(.chein(.body, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .background(CheinColor.swipeDelete, in: Capsule())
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
            Text(hub.text(C("没能完成", "That didn't finish")))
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
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(CheinColor.swipeDelete, in: Capsule())
                }
                .buttonStyle(LanePressStyle())
                Button {
                    dismiss()
                } label: {
                    Text(hub.text(C("先不弄了", "Leave it")))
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
        let uncovered = deck.layers.count <= 1
        withAnimation(CheinMotion.glass) { material = false }
        withAnimation(CheinMotion.pop) { shown = false } completion: {
            if uncovered { deck.cover = 0 }
            deck.pop()
        }
    }
}
