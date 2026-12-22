import SwiftUI

// r17 L34 teammate signals and team phrases (mini-program cy-team-social 找队友 panel). Hidden unless the shipped
// China composition built the player grant (`playerGapService`) and the server says this player has a teammate here.

@MainActor enum TeamSignalCopy {
    static func name(_ state: TeamSignalState, _ slot: Int, _ locale: Locale) -> String {
        state.name(slot) ?? appLocalized("teamSignal.teammate", locale: locale)
    }
    static func action(_ kind: TeamSignalKind, _ name: String, _ locale: Locale) -> String {
        switch kind {
        case .help: appLocalized("teamSignal.act.help \(name)", locale: locale)
        case .hint: appLocalized("teamSignal.act.hint \(name)", locale: locale)
        case .ready: appLocalized("teamSignal.act.ready \(name)", locale: locale)
        case .thanks: appLocalized("teamSignal.act.thanks \(name)", locale: locale)
        }
    }
    static func line(_ signal: TeamSignalState.Signal, _ state: TeamSignalState, _ locale: Locale) -> String {
        let incoming = state.isIncoming(signal)
        let name = Self.name(state, incoming ? signal.fromSlot : signal.toSlot, locale)
        switch (signal.kind, incoming) {
        case (.help, true): return appLocalized("teamSignal.in.help \(name)", locale: locale)
        case (.hint, true): return appLocalized("teamSignal.in.hint \(name)", locale: locale)
        case (.ready, true): return appLocalized("teamSignal.in.ready \(name)", locale: locale)
        case (.thanks, true): return appLocalized("teamSignal.in.thanks \(name)", locale: locale)
        case (.help, false): return appLocalized("teamSignal.out.help \(name)", locale: locale)
        case (.hint, false): return appLocalized("teamSignal.out.hint \(name)", locale: locale)
        case (.ready, false): return appLocalized("teamSignal.out.ready \(name)", locale: locale)
        case (.thanks, false): return appLocalized("teamSignal.out.thanks \(name)", locale: locale)
        }
    }
    static func reason(_ reason: TeamSignalReason, _ name: String, _ locale: Locale) -> String {
        switch reason {
        case .harassment: appLocalized("teamSignal.report.harassment \(name)", locale: locale)
        case .spam: appLocalized("teamSignal.report.spam \(name)", locale: locale)
        case .inappropriate: appLocalized("teamSignal.report.inappropriate \(name)", locale: locale)
        }
    }
}

private struct TeamSignalChipKey: EnvironmentKey { static let defaultValue: AnyView? = nil }
extension EnvironmentValues {
    /// The 找队友 chip. `TeamSocialHostModifier` shows it in its top row, so the play screen has one team row, not two.
    var teamSignalChip: AnyView? {
        get { self[TeamSignalChipKey.self] }
        set { self[TeamSignalChipKey.self] = newValue }
    }
}

/// The compact team chip on the play screen: 找队友, or the newest signal a teammate sent.
@MainActor struct TeamSignalHostModifier: ViewModifier {
    let activityID: Int?
    var nodeID: Int? = nil
    @Environment(\.playerGapService) private var service
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @State private var model: TeamSignalCoordinator?
    @State private var panel = false
    /// Bumped when a stop opens after polling stopped for a lone player.
    @State private var round = 0

    private var live: TeamSignalCoordinator? { model?.state.available == true ? model : nil }

    private func chip(_ live: TeamSignalCoordinator) -> some View {
        Button { panel = true } label: {
            Label {
                Text(verbatim: live.fresh.map { TeamSignalCopy.line($0, live.state, locale) }
                    ?? appLocalized("teamSignal.open", locale: locale))
                    .lineLimit(1)
            } icon: { Image(systemName: "person.2.wave.2") }
        }
        .buttonStyle(CYPillButtonStyle(style: live.fresh == nil ? .tertiary : .primary, fullWidth: false))
        .accessibilityIdentifier("teamSignal.open")
    }

    func body(content: Content) -> some View {
        content
            .environment(\.teamSignalChip, live.map { AnyView(chip($0)) })
            .sheet(isPresented: $panel) { if let model { TeamSignalPanel(model: model) } }
            .task(id: "\(activityID ?? 0)|\(scenePhase == .active)|\(round)") {
                guard let activityID, activityID > 0, let service else { model = nil; return }
                guard scenePhase == .active else { return }
                let coordinator: TeamSignalCoordinator
                if let model, model.activityID == activityID { coordinator = model }
                else { coordinator = TeamSignalCoordinator(service: service, activityID: activityID) }
                model = coordinator
                while !Task.isCancelled {
                    await coordinator.refresh()
                    if coordinator.alone { return }
                    if panel { coordinator.markSeen() }
                    try? await Task.sleep(nanoseconds: PlayerGapService.teamSignalPollSeconds * 1_000_000_000)
                }
            }
            .onChange(of: nodeID) { _, id in if id != nil, model?.alone == true { round += 1 } }
    }
}

@MainActor struct TeamSignalPanel: View {
    @Bindable var model: TeamSignalCoordinator
    @State private var picked: Int?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            List {
                if let slot = model.state.target(picked) {
                    teammateSection(slot)
                    phraseSection
                    logSection
                    muteSection(slot)
                }
            }
            .navigationTitle(Text("teamSignal.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("teamSignal.done") { dismiss() } } }
            .alert(Text("teamSignal.failed"), isPresented: Binding(get: { model.failure != nil }, set: { if !$0 { model.clearFailure() } })) {
                Button("teamSignal.done", role: .cancel) { model.clearFailure() }
            } message: { if let text = model.failure, !text.isEmpty { Text(verbatim: text) } }
        }
        .presentationDetents([.medium, .large])
        .onAppear { model.markSeen() }
        .onDisappear { model.markSeen() }
    }

    private func teammateSection(_ slot: Int) -> some View {
        let name = TeamSignalCopy.name(model.state, slot, locale)
        return Section {
            if model.state.peers.count > 1 {
                Picker("teamSignal.title", selection: Binding(get: { slot }, set: { picked = $0 })) {
                    ForEach(model.state.peers) { peer in
                        Text(verbatim: TeamSignalCopy.name(model.state, peer.slot, locale)).tag(peer.slot)
                    }
                }
                .accessibilityIdentifier("teamSignal.teammate")
            }
            ForEach(model.state.kinds, id: \.self) { kind in
                Button { Task { await model.send(kind, to: slot) } } label: {
                    Label { Text(verbatim: TeamSignalCopy.action(kind, name, locale)) } icon: { Image(systemName: Self.symbol(kind)) }
                }
                .disabled(model.busy)
                .accessibilityIdentifier("teamSignal.send.\(kind.rawValue)")
            }
        }
    }

    @ViewBuilder private var phraseSection: some View {
        if !model.state.phrases.isEmpty {
            Section("teamSignal.phrases") {
                ForEach(model.state.phrases) { phrase in
                    Button { Task { await model.say(phrase.id) } } label: {
                        HStack {
                            Text(verbatim: phrase.text)
                            Spacer(minLength: 0)
                            if model.sentPhraseID == phrase.id {
                                Image(systemName: "checkmark").accessibilityLabel(Text("teamSignal.sent"))
                            }
                        }
                    }
                    .foregroundStyle(.primary)
                    .disabled(model.busy)
                    .accessibilityIdentifier("teamSignal.phrase.\(phrase.id)")
                }
            }
        }
    }

    @ViewBuilder private var logSection: some View {
        if !model.state.signals.isEmpty {
            Section {
                ForEach(model.state.signals.reversed()) { signal in
                    HStack {
                        Text(verbatim: TeamSignalCopy.line(signal, model.state, locale))
                        Spacer(minLength: 0)
                        if model.state.canReport(signal) { reportMenu(signal) }
                        else if signal.reported { Text("teamSignal.reported").foregroundStyle(.secondary) }
                    }
                }
            }
        }
    }

    private func reportMenu(_ signal: TeamSignalState.Signal) -> some View {
        let name = TeamSignalCopy.name(model.state, signal.fromSlot, locale)
        return Menu {
            ForEach(TeamSignalReason.allCases, id: \.self) { reason in
                Button(role: .destructive) { Task { await model.report(signal.id, reason: reason) } } label: {
                    Text(verbatim: TeamSignalCopy.reason(reason, name, locale))
                }
            }
        } label: { Text("teamSignal.report") }
        .disabled(model.busy)
        .accessibilityIdentifier("teamSignal.report.\(signal.id)")
    }

    private func muteSection(_ slot: Int) -> some View {
        let muted = model.state.mutedSlots.contains(slot)
        let name = TeamSignalCopy.name(model.state, slot, locale)
        return Section {
            Button { Task { await model.setMuted(!muted, slot: slot) } } label: {
                if muted { Text("teamSignal.unmute \(name)") } else { Text("teamSignal.mute \(name)") }
            }
            .disabled(model.busy)
            .accessibilityIdentifier("teamSignal.mute")
        }
    }

    private static func symbol(_ kind: TeamSignalKind) -> String {
        switch kind {
        case .help: "hand.raised"
        case .hint: "lightbulb"
        case .ready: "checkmark.circle"
        case .thanks: "star"
        }
    }
}
