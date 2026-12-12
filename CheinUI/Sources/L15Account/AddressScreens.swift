import CheinDesign
import SwiftUI

struct AddressListScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    let params: [String: String]
    @State private var phase: String
    @State private var picked: String?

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
                    subtitle: params["pick"] == "1" ? C("选择本次报名的参与人", "Choose participants for this sign-up") : nil
                )
                if phase == "refreshing" {
                    LaneBanner(text: C("正在更新参与人信息…", "Updating participant info…"))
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
            try? await Task.sleep(for: .seconds(AccountMetrics.settle))
            if phase == "refreshing" || phase == "retrying" { phase = "normal" }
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
            ProgressView()
                .tint(CheinColor.textSecondary)
                .frame(maxWidth: .infinity)
        } else if phase == "error" {
            AccountStatus(
                systemImage: "exclamationmark.triangle",
                title: C("参与人信息加载失败", "Couldn't load attendee info"),
                detail: C("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
                actionTitle: C("重试", "Retry")
            ) { phase = "retrying" }
        } else if phase == "empty" || hub.addresses.isEmpty {
            AccountStatus(
                systemImage: "person",
                title: C("还没有参与人信息", "No participant info yet"),
                detail: C("添加后，报名时一键填入", "Once added, fill it in with one tap when signing up")
            )
        } else if phase == "normal" || phase == "refreshing" {
            AccountGroup {
                ForEach(hub.addresses) { person in
                    row(person)
                }
            }
            AccountFoot(text: C("报名活动时可直接选择，手机号仅用于活动联系", "Choose one when signing up. Phone number is only used for event contact"))
        }
    }

    private func row(_ person: AccountAddress) -> some View {
        HStack(spacing: AccountMetrics.tight) {
            Button {
                picked = person.id
                hub.say(selectedCopy(person.name), haptic: .selection)
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: AccountMetrics.tight) {
                    Text(person.name)
                        .font(.chein(.body, weight: .semibold))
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
            .buttonStyle(.plain)
            Button {
                hub.go(CheinLink.to("address-edit"), params: ["id": person.id])
            } label: {
                Text(hub.text(C("编辑", "Edit")))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(.plain)
            Button {
                hub.ask(
                    C("删除参与人信息？", "Delete attendee info?"),
                    message: deleteMessage(person.name),
                    confirm: C("删除", "Delete"),
                    destructive: true
                ) {
                    withAnimation(CheinMotion.push) {
                        hub.addresses.removeAll { $0.id == person.id }
                    }
                    hub.say(C("已删除", "Deleted"))
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(hub.text(deleteName(person.name))))
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .background(picked == person.id ? CheinColor.accent.opacity(0.14) : Color.clear)
        .animation(CheinMotion.glass, value: picked)
    }
}

struct AddressEditScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    let params: [String: String]
    @State private var phase: String
    @State private var name = ""
    @State private var phone = ""
    @State private var seeded = false
    @State private var saving = false
    @State private var formNote: String?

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

    private var missing: CheinCopy {
        if !nameOK { return C("请填写姓名", "Enter your name") }
        if phone.filter(\.isNumber).count >= 11 { return C("手机号格式不正确", "Phone number format is incorrect") }
        return C("请输入 11 位手机号", "Enter an 11-digit phone number")
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav(trailing: editing ? AnyView(AccountIconButton(systemImage: "trash", label: C("删除", "Delete"), action: remove)) : nil)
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
                ProgressView()
                    .tint(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity)
            } else if phase == "error" {
                AccountLargeTitle(title: heading)
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("参与人信息读取失败", "Couldn't read attendee info"),
                    detail: C("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
                    actionTitle: C("重新加载", "Reload")
                ) { phase = "reloading" }
            } else if phase == "normal" || phase == "edit" || phase == "invalid" || phase == "submitting" || phase == "success" || phase == "failed" {
                ScrollView {
                    AccountLargeTitle(title: heading)
                    ParticipantField(
                        title: C("姓名", "Name"),
                        placeholder: C("输入姓名", "Enter your name"),
                        text: $name,
                        hint: phase == "invalid" && !nameOK ? C("请填写姓名", "Enter your name") : C("", ""),
                        error: nameError,
                        limit: 20,
                        focusEmptyHint: C("请填写姓名", "Enter your name")
                    )
                    ParticipantField(
                        title: C("手机号", "Phone number"),
                        placeholder: C("输入手机号", "Enter a phone number"),
                        text: $phone,
                        hint: phoneHint,
                        error: phoneError,
                        limit: 11,
                        phone: true
                    )
                    AccountGroup {
                        AccountRow(
                            title: C("使用本机号码", "Use this device's number"),
                            subtitle: C("138****8001", "138****8001"),
                            systemImage: "phone",
                            action: useDevice
                        )
                    }
                    .padding(.top, CheinSpace.side)
                    if phase == "submitting" {
                        LaneBanner(text: C("正在保存参与人信息 · 请勿离开本页", "Saving participant info · Don't leave this page"))
                    } else if phase == "success" {
                        LaneBanner(tone: .success, text: C("参与人信息已保存", "Attendee info saved"))
                    } else if phase == "failed" {
                        LaneBanner(tone: .failure, text: C("参与人信息没有保存", "Attendee info wasn't saved"), actionTitle: C("重试保存", "Retry saving")) {
                            save()
                        }
                    }
                }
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
        }
        .onAppear(perform: seed)
        .task(id: phase) {
            if phase == "submitting", state == "submitting" {
                try? await Task.sleep(for: .seconds(AccountMetrics.settle))
                if phase == "submitting" { phase = "success" }
            } else if phase == "reloading" {
                try? await Task.sleep(for: .seconds(AccountMetrics.settle))
                if phase == "reloading" { phase = editing ? "edit" : "normal" }
            }
        }
        .task(id: saving) {
            guard saving else { return }
            try? await Task.sleep(for: .seconds(AccountMetrics.settle))
            guard saving else { return }
            commitSave()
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
        let count = phone.filter(\.isNumber).count
        if count >= 11 && !phoneOK { return true }
        return phase == "invalid" && !phoneOK
    }

    private var phoneHint: CheinCopy {
        let count = phone.filter(\.isNumber).count
        if count >= 11 && !phoneOK {
            return C("手机号格式不正确", "Phone number format is incorrect")
        }
        if phase == "invalid" && !phoneOK {
            return C("请输入 11 位手机号", "Enter an 11-digit phone number")
        }
        return C("仅用于活动当天联系", "Used only to contact you on the event day")
    }

    private func seed() {
        guard !seeded else { return }
        seeded = true
        if phase == "invalid" {
            name = ""
            phone = "1380000"
        } else if let existing {
            name = existing.name
            phone = existing.phone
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
            hub.addresses.append(AccountAddress(id: "a\(hub.addresses.count + 3)", name: trimmed, phone: digits))
        }
        hub.say(C("参与人信息已保存", "Attendee info saved"))
        hub.back()
    }

    private func remove() {
        let id = existing?.id ?? "a1"
        hub.ask(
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
    var focusEmptyHint: CheinCopy?
    @FocusState private var focused: Bool

    private var shownHint: CheinCopy {
        if let focusEmptyHint, focused, text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return focusEmptyHint
        }
        return hint
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.hair) {
            HStack(spacing: AccountMetrics.hair) {
                Text(hub.text(title))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                Text("*")
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.destructive)
            }
            TextField(hub.text(placeholder), text: $text)
                .focused($focused)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .background(error ? CheinColor.destructive.opacity(AccountMetrics.dim) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                #if os(iOS)
                .keyboardType(phone ? .phonePad : .default)
                #endif
                .onChange(of: text) { _, newValue in
                    if newValue.count > limit {
                        text = String(newValue.prefix(limit))
                    }
                }
            Text(hub.text(shownHint))
                .font(.chein(.footnote))
                .foregroundStyle(error ? CheinColor.destructive : CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CheinSpace.side)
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

private func deleteMessage(_ name: String) -> CheinCopy {
    switch name {
    case "林野": return C("删除「林野」后，报名时需要重新填写", "Delete “ Lin Ye”, you'll need to fill it in again when signing up")
    case "周小满": return C("删除「周小满」后，报名时需要重新填写", "Delete “ Zhou Xiaoman”, you'll need to fill it in again when signing up")
    default: return C("删除「\(name)」后，报名时需要重新填写", "Delete “ \(name)”, you'll need to fill it in again when signing up")
    }
}

private struct AccountBusyBar: View {
    var destructive = false

    var body: some View {
        ProgressView()
            .tint(destructive ? CheinColor.destructive : CheinColor.primaryText)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(destructive ? CheinColor.destructive.opacity(AccountMetrics.dim) : CheinColor.primaryFill, in: Capsule())
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, AccountMetrics.tight)
    }
}

private struct LaneBanner: View {
    @EnvironmentObject private var hub: AccountHub
    enum Tone { case info, success, failure }
    var tone: Tone = .info
    let text: CheinCopy
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        let ink = tone == .failure ? CheinColor.destructive : (tone == .success ? CheinColor.success : CheinColor.accent)
        let wash = (tone == .failure ? CheinColor.sealInk : ink).opacity(0.14)
        HStack(alignment: .center, spacing: AccountMetrics.tight) {
            Image(systemName: tone == .failure ? "exclamationmark.triangle" : (tone == .success ? "checkmark.circle" : "info.circle"))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(ink)
            Text(hub.text(text))
                .font(.chein(.footnote))
                .foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(hub.text(actionTitle))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, AccountMetrics.tight)
        .background(wash, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}
