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
                    AccountBanner(text: C("正在更新参与人信息…", "Updating participant info…"))
                }
                bodyContent
            }
            if !["signed-out", "loading", "error"].contains(phase) {
                AccountPrimaryBar(title: C("新增参与人信息", "Add participant info"), enabled: true) {
                    hub.go("address-edit")
                }
            }
        }
        .task(id: phase) {
            guard phase == "refreshing" else { return }
            try? await Task.sleep(for: .seconds(CheinUndo.window))
            if phase == "refreshing" { phase = "normal" }
        }
    }

    @ViewBuilder private var bodyContent: some View {
        if phase == "signed-out" {
            AccountStatus(
                systemImage: "person",
                title: C("登录后查看", "Log in to view"),
                detail: C("登录后管理常用参与人信息", "Log in to manage frequent participant info"),
                actionTitle: C("登录", "Sign in")
            ) { hub.go("login") }
        } else if phase == "loading" {
            AccountSkeleton()
        } else if phase == "error" {
            AccountStatus(systemImage: "exclamationmark.triangle", title: C("参与人信息加载失败", "Couldn't load attendee info"))
        } else if phase == "empty" || hub.addresses.isEmpty {
            AccountStatus(
                systemImage: "person",
                title: C("还没有参与人信息", "No participant info yet"),
                detail: C("添加后，报名时一键填入", "Once added, fill it in with one tap when signing up")
            )
        } else {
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
                hub.say(C("已选择 \(person.name)", "Selected \(person.name)"), haptic: .selection)
            } label: {
                VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                    Text(person.name)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(masked(person.phone))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                hub.go("address-edit", params: ["id": person.id])
            } label: {
                Text(hub.text(C("编辑", "Edit")))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(.plain)
            Button {
                hub.ask(
                    C("删除参与人信息？", "Delete attendee info?"),
                    message: C("删除「\(person.name)」后，报名时需要重新填写", "After deleting \(person.name), you'll need to fill this in again when you sign up"),
                    confirm: C("删除", "Delete"),
                    destructive: true
                ) {
                    hub.addresses.removeAll { $0.id == person.id }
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
            .accessibilityLabel(Text(hub.text(C("删除\(person.name)", "Delete \(person.name)"))))
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .background(picked == person.id ? CheinColor.accent.opacity(AccountMetrics.dim) : Color.clear)
    }

    private func masked(_ phone: String) -> String {
        let digits = phone.filter(\.isNumber)
        guard digits.count >= 7 else { return phone }
        return "\(digits.prefix(3))****\(digits.suffix(4))"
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
            } else if phase == "error" {
                AccountLargeTitle(title: heading)
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("参与人信息读取失败", "Couldn't read attendee info"),
                    actionTitle: C("重新加载", "Reload")
                ) { phase = editing ? "edit" : "normal" }
            } else {
                ScrollView {
                    AccountLargeTitle(title: heading)
                    AccountField(
                        title: C("姓名", "Name"),
                        required: true,
                        text: $name,
                        hint: name.isEmpty ? C("", "") : (nameOK ? C("", "") : C("请填写姓名", "Enter your name")),
                        error: !name.isEmpty && !nameOK,
                        limit: 20
                    )
                    AccountField(
                        title: C("手机号", "Phone number"),
                        required: true,
                        text: $phone,
                        hint: phoneHint,
                        error: phone.filter(\.isNumber).count >= 11 && !phoneOK,
                        limit: 11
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
                        AccountBanner(text: C("正在保存参与人信息 · 请勿离开本页", "Saving participant info · Don't leave this page"))
                    } else if phase == "success" {
                        AccountBanner(tone: .success, text: C("参与人信息已保存", "Attendee info saved"))
                    } else if phase == "failed" {
                        AccountBanner(tone: .failure, text: C("参与人信息没有保存", "Attendee info wasn't saved"), actionTitle: C("重试保存", "Retry saving")) {
                            save()
                        }
                    }
                }
                AccountPrimaryBar(
                    title: phase == "submitting" ? C("保存中…", "Saving…") : C("保存参与人信息", "Save participant info"),
                    enabled: complete && phase != "submitting",
                    missing: complete ? nil : missing
                ) { save() }
            }
        }
        .onAppear(perform: seed)
        .task(id: phase) {
            guard phase == "submitting", state == "submitting" || seeded else { return }
            try? await Task.sleep(for: .seconds(CheinUndo.window))
            if phase == "submitting" { phase = "success" }
        }
    }

    private var heading: CheinCopy {
        editing ? C("编辑参与人", "Edit participants") : C("新增参与人", "Add participant")
    }

    private var phoneHint: CheinCopy {
        if phone.filter(\.isNumber).count >= 11 && !phoneOK {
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
