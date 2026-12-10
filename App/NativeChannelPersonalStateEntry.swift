import SwiftUI

@MainActor struct NativeChannelPersonalStateEntry: View {
    let channels: any NativeChannelManagementIntegrationContextProviding
    let channelID: NativeChannelManagementID
    let makeFlow: (NativeChannelManagementIntegrationContext) -> NativeChannelPersonalStateFlow?
    @State private var flow: NativeChannelPersonalStateFlow?
    @State private var generation = 0
    @State private var retryConfirmation = false
    @State private var attempted = false
    /// Presentation copy for the change under review; Core keeps the real request.
    @State private var reviewing: Review?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    private struct Review: Equatable { let field: NativeChannelPersonalStateFlow.Field; let value: Bool }
    var body: some View {
        Group {
            if let flow,flow.isCurrent {
                // std-refs Liquid Dark: grouped cards on the canvas (no default Form), spacing separates rows.
                ScrollView {
                    VStack(alignment: .leading, spacing: CYDS.Liquid.groupGap) {
                        if showsStatus(flow) {
                            CYGroupedCard {
                                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                    if flow.state == .loading || flow.state == .submitting || flow.readingCurrent { ProgressView() }
                                    if flow.state == .unknown { NativeChannelFlowNotice(title:Text("d7.channelPersonal.unknown"),symbol:"clock.arrow.circlepath") }
                                    if flow.state == .unavailable { NativeChannelFlowNotice(title:Text("d7.channelPersonal.unavailable"),symbol:"lock") }
                                    if flow.currentReadFailed { Text("d7.channelPersonal.readFailed").fixedSize(horizontal:false,vertical:true) }
                                    if flow.state == .appliedHidden { Text("d7.channelPersonal.appliedHidden").fixedSize(horizontal:false,vertical:true) }
                                    if flow.hasPending {
                                        Button("d7.channelPersonal.check") { Task { await flow.refresh() } }
                                            .buttonStyle(.cy(.secondary)).disabled(!flow.canRecover)
                                        Button("d7.channelPersonal.retry") { retryConfirmation=true }
                                            .buttonStyle(.cy(.secondary)).disabled(!flow.canRetry)
                                    }
                                }
                                .padding(.horizontal, CYDS.Space.x4)
                                .padding(.vertical, CYDS.Space.x2)
                            }
                        }
                        if let value=flow.currentState {
                            personalSection("d7.channelPersonal.list") {
                                CYCardRow(systemImage: value.pinned ? "pin.slash" : "pin",
                                          title: LocalizedStringKey(value.pinned ? "d7.channelPersonal.unpin" : "d7.channelPersonal.pin"),
                                          action: { prepare(flow,.pinned,!value.pinned) })
                                CYCardRow(systemImage: value.hidden ? "eye" : "eye.slash",
                                          title: LocalizedStringKey(value.hidden ? "d7.channelPersonal.show" : "d7.channelPersonal.hide"),
                                          action: { prepare(flow,.hidden,!value.hidden) })
                            }
                            .disabled(!flow.canPrepare)
                            personalSection("d7.channelPersonal.notifications") {
                                CYCardRow(systemImage: "bell", title: "d7.channelPersonal.mute") {
                                    Text(muteStatus(value))
                                        .cyText(.label, weight: .regular)
                                        .foregroundStyle(CYDS.Tone.text2)
                                        .multilineTextAlignment(.trailing)
                                        .fixedSize(horizontal:false,vertical:true)
                                }
                                if !value.permanentMuted {
                                    CYCardRow(systemImage: "bell.slash", title: "d7.channelPersonal.muteOn", action: { prepare(flow,.muted,true) })
                                        .disabled(!flow.canPrepare)
                                }
                                if value.muted || value.permanentMuted || value.mutedUntil != nil {
                                    CYCardRow(systemImage: "bell.badge", title: "d7.channelPersonal.muteOff", action: { prepare(flow,.muted,false) })
                                        .disabled(!flow.canPrepare)
                                }
                            }
                        }
                        if flow.state == .reviewing {
                            CYGroupedCard {
                                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                    if let reviewing { Text(LocalizedStringKey(reviewKey(reviewing))).fixedSize(horizontal:false,vertical:true) }
                                    Button("d7.channelPersonal.confirm") { Task { await flow.confirm() } }.nativeChannelFlowAction()
                                    Button("d7.channelPersonal.cancel") { flow.cancelReview() }.buttonStyle(.cy(.secondary))
                                }
                                .padding(.horizontal, CYDS.Space.x4)
                                .padding(.vertical, CYDS.Space.x2)
                            }
                        }
                    }
                    .padding(.horizontal, CYDS.Liquid.margin)
                    .padding(.vertical, CYDS.Space.x4)
                }
                .refreshable { await flow.refresh() }
                // std-refs Liquid Dark: non-destructive confirm = tier-1 floating dialog.
                .cyRevolutConfirmModal(
                    isPresented: $retryConfirmation,
                    title: appLocalized("d7.channelPersonal.retryConfirm", locale: locale),
                    primaryTitle: appLocalized("d7.channelPersonal.retry", locale: locale),
                    secondaryTitle: appLocalized("d7.channelPersonal.cancel", locale: locale),
                    onPrimary: {
                        retryConfirmation = false
                        Task { await flow.retryOriginal() }
                    }
                )
            } else if attempted {
                ContentUnavailableView {
                    Label("d7.channelPersonal.unavailableTitle", systemImage: "pin.slash")
                } actions: { CYStateActions {
                    Button("d7.channelPersonal.reload") { Task { await open() } }
                } }
            } else {
                CYSkeleton(variant: .row, label: "d7.channelActivity.loading")
                    .padding(.horizontal, Theme.Space.pageX)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .nativeChannelFlowPage()
        .navigationTitle(Text("d7.channelPersonal.title")).navigationBarTitleDisplayMode(.inline)
        .task { await open() }
        .task { while !Task.isCancelled { if let flow,!flow.isCurrent { close() };do { try await Task.sleep(nanoseconds:500_000_000) } catch { return } } }
        .onChange(of:scenePhase) { _,phase in if phase == .active { Task { await open() } } else { close() } }
        .onDisappear { close() }.privacySensitive()
    }
    /// Section title over one grouped card (std-refs: no list chrome, 24 pt between groups).
    private func personalSection<Rows: View>(_ title: LocalizedStringKey, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(title)
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, CYDS.Space.x1)
            CYGroupedCard { rows() }
        }
    }
    private func showsStatus(_ flow: NativeChannelPersonalStateFlow) -> Bool {
        if flow.readingCurrent || flow.currentReadFailed || flow.hasPending { return true }
        switch flow.state {
        case .loading, .submitting, .unknown, .unavailable, .appliedHidden: return true
        default: return false
        }
    }
    private func prepare(_ flow: NativeChannelPersonalStateFlow,_ field: NativeChannelPersonalStateFlow.Field,_ value: Bool) {
        reviewing = Review(field: field, value: value)
        flow.prepare(field,value:value)
    }
    private func reviewKey(_ review: Review) -> String {
        switch review.field {
        case .pinned: return review.value ? "d7.channelPersonal.review.pin" : "d7.channelPersonal.review.unpin"
        case .hidden: return review.value ? "d7.channelPersonal.review.hide" : "d7.channelPersonal.review.show"
        case .muted: return review.value ? "d7.channelPersonal.review.mute" : "d7.channelPersonal.review.unmute"
        }
    }
    private func muteStatus(_ value: NativeChannelPersonalStateFlow.Snapshot) -> String {
        if value.permanentMuted { return appLocalized("d7.channelPersonal.mutedOn", locale: locale) }
        if let until = value.mutedUntil {
            let shown = NativeChannelNotificationCommand.instant(until).map { $0.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale)) } ?? until
            return String(format: appLocalized("d7.channelPersonal.mutedUntil", locale: locale), locale: locale, shown)
        }
        if value.muted { return appLocalized("d7.channelPersonal.mutedOn", locale: locale) }
        return appLocalized("d7.channelPersonal.mutedOff", locale: locale)
    }
    private func close() { generation += 1;flow?.deactivate();flow=nil;retryConfirmation=false }
    private func open() async {
        close();attempted=false;let run=generation
        defer { if run == generation { attempted=true } }
        do {
            let captured=try await channels.currentChannelContext(channelID:channelID)
            guard run == generation,scenePhase == .active,!Task.isCancelled,channels.contextIsCurrent(captured),let owner=makeFlow(captured) else { return }
            await owner.activate();guard run == generation,scenePhase == .active,!Task.isCancelled else { owner.deactivate();return };flow=owner
        } catch { }
    }
}
