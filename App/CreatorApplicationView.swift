import SwiftUI

@MainActor struct CreatorApplicationView: View {
    let coordinator: CreatorApplicationCoordinator
    /// Existing center reader supplies status; normal host recreates on reader.scope changes.
    let reader: any CreatorContentReading
    let onCenterRefresh: () -> Void
    @State private var name = ""; @State private var bio = ""
    @State private var center: CreatorContentCenter?
    @State private var review: CreatorApplicationReview?
    @State private var busy = false; @State private var message = ""
    @State private var loading = true
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    private var zh: Bool { locale.language.languageCode?.identifier == "zh" }
    var body: some View {
        Form {
            Section {
                Label(zh ? "成为创作者" : "Become a creator", systemImage: "paintbrush.pointed.fill")
                    .font(.headline).accessibilityAddTraits(.isHeader)
            } footer: {
                Text(zh ? "把你的路线和故事分享给这座城市。" : "Share your own routes and stories with the city.")
            }
            switch center?.status {
            case .notApplied?:
                Section {
                    TextField(zh ? "创作者名称" : "Creator name", text: $name).textContentType(.nickname).submitLabel(.next).accessibilityIdentifier("creatorApplication.name")
                    TextField(zh ? "简介（选填）" : "Bio (optional)", text: $bio, axis: .vertical).lineLimit(3...6).accessibilityIdentifier("creatorApplication.bio")
                } footer: {
                    Text(zh ? "每个账号可申请一次，提交后由平台审核。" : "Each account can apply once. The team reviews every application.")
                }
                Section { Button(zh ? "审阅申请" : "Review application") { Task {
                    busy = true; defer { busy = false }
                    do { review = try await coordinator.prepare(CreatorApplicationDraft(creatorName: name, bio: bio)) }
                    catch { message = PublisherLifecycleCopy.error(error, zh: zh) }
                } }
                .disabled(busy || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("creatorApplication.review") }
            case .rejected?:
                Section {
                    Label(zh ? "申请未通过" : "Application not approved", systemImage: "xmark.circle").accessibilityIdentifier("creatorApplication.rejected")
                    if let reason = center?.rejectReason, !reason.isEmpty { Text(reason).foregroundStyle(.secondary) }
                } footer: {
                    Text(zh ? "每个账号只能申请一次，暂不支持再次申请。" : "Each account can apply once, so you can't apply again for now.")
                }
            case .pending?:
                Section {
                    Label(zh ? "申请审核中" : "Application under review", systemImage: "clock").accessibilityIdentifier("creatorApplication.pending")
                } footer: {
                    Text(zh ? "审核结果会显示在这里，可点“刷新状态”查看。" : "The result will appear here. Tap Refresh status to check.")
                }
            case .approved?:
                Section {
                    Label(zh ? "你已是创作者" : "You're a creator", systemImage: "checkmark.seal").accessibilityIdentifier("creatorApplication.approved")
                } footer: {
                    Text(zh ? "现在可以发布你的路线和故事。" : "You can now publish your routes and stories.")
                }
            case .unknown?:
                Section {
                    Label(zh ? "暂时无法确认申请状态" : "Can't confirm your application status", systemImage: "questionmark.circle").accessibilityIdentifier("creatorApplication.unknown")
                } footer: {
                    Text(zh ? "请稍后点“刷新状态”再试。" : "Tap Refresh status to try again later.")
                }
            case nil:
                if loading {
                    CYSkeleton(variant: .formSection, labelText: Text(zh ? "正在读取申请状态…" : "Loading application status…"))
                        .accessibilityIdentifier("creatorApplication.loading")
                        .listRowBackground(Color.clear)
                } else {
                    Section {
                        Label(zh ? "无法读取申请状态" : "Couldn't load your application status", systemImage: "exclamationmark.triangle").accessibilityIdentifier("creatorApplication.loadFailed")
                    } footer: {
                        Text(zh ? "请检查网络后点“刷新状态”重试。" : "Check your connection, then tap Refresh status.")
                    }
                }
            }
            if let review {
                Section(zh ? "申请审阅" : "Application review") {
                    Text(review.draft.creatorName); Text(review.draft.bio ?? "")
                    Text(zh ? "将向创作者审核服务提交上述资料。" : "Submit these details to the creator application service.")
                    Button(zh ? "确认提交" : "Confirm submission") { Task {
                        busy = true; let result = await coordinator.confirm(review, approved: true)
                        switch result {
                        case .submitted(let updated): center = updated; message = zh ? "申请已提交，正在等待审核。" : "Application submitted. It's now under review."; onCenterRefresh()
                        case .notSaved: message = zh ? "服务器未保存申请。" : "The server did not save this application."
                        case .notSent: message = zh ? "未发送。提交权限未启用或审阅过期。" : "Not sent. Submission is disabled or review expired."
                        case .unknown: message = zh ? "结果未知。请刷新核实，勿重复提交。" : "Outcome unknown. Refresh to verify; do not resubmit."
                        case .rejected(let text): message = text
                        }
                        self.review = nil; busy = false
                    } }.disabled(busy).accessibilityIdentifier("creatorApplication.confirm")
                }
            }
            if !message.isEmpty { Text(message).accessibilityIdentifier("creatorApplication.message") }
            Section { Button(zh ? "刷新状态" : "Refresh status") { Task { await refresh() } }.disabled(busy) }
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .navigationTitle(zh ? "申请成为创作者" : "Apply as a creator").navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
        .onChange(of: name) { _, _ in clear() }.onChange(of: bio) { _, _ in clear() }
        .onDisappear { clear() }.onChange(of: phase) { _, value in if value != .active { clear() } }
    }
    private func clear() { coordinator.invalidate(); review = nil }
    private func refresh() async {
        clear(); busy = true; loading = true; defer { busy = false; loading = false }
        do { center = try await reader.center() } catch { center = nil; message = PublisherLifecycleCopy.error(error, zh: zh) }
    }
}
