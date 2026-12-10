import SwiftUI

@MainActor struct NativeChannelMessageBubbleView: View {
    @Environment(\.locale) private var locale
    let snapshot: NativeChannelMessageSnapshot
    let isCurrent: () -> Bool
    let locateOriginal: (NativeChannelMessageID) -> Void
    /// Existing owner consumes its own trusted poll/chain/card/attachment contracts.
    var videoOwner: IMVideoCoordinator? = nil
    var fileOwner: IMFileCoordinator? = nil
    var voiceOwner: IMVoiceCoordinator? = nil
    var attachmentPreview: NativeChannelAttachmentPreviewFlow? = nil
    var pollCoordinator: ((Int, GroupPollReference?) -> GroupPollCoordinator?)? = nil
    var chainCoordinator: ((Int, NativeChannelChainReference?) -> NativeChannelChainFlow?)? = nil
    var checkinCoordinator: ((Int) -> NativeChannelCheckinFlow?)? = nil
    var openExistingType: ((NativeChannelMessageSnapshot) -> Void)?
    @Environment(\.imRecipientPreview) private var recipientPreview
    @State private var presentsVideo = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !isCurrent() { unavailable("message.unavailable") }
            else if snapshot.status == 1 { unavailable("message.recalled", symbol: "arrow.uturn.backward", tone: .orange) }
            else if snapshot.status != 0 { unavailable("message.unavailable") }
            else {
                if let quote = snapshot.reply { quoteRow(quote) }
                switch snapshot.kind {
                case .image:
                    // G-020 (design P1): the real photo, drawn in the bubble after one explicit tap (no generated art).
                    if let attachmentPreview {
                        NativeChannelInlineImageView(flow: attachmentPreview, current: isCurrent)
                    } else { note("attachment.unavailable") }
                    MessagingMessageContent(message: snapshot.message)
                case .text, .poll:
                    MessagingMessageContent(message: snapshot.message)
                case .card:
                    if let day = NativeChannelCheckinReminder.day(in: snapshot) {
                        Label { Text("checkin.day \(day)", tableName: "NativeChannelMessage") } icon: { Image(systemName: "calendar.badge.checkmark").accessibilityHidden(true) }
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        if let checkinCoordinator {
                            openLink("checkin.open") {
                                NativeChannelCheckinLaunchView(makeFlow: { checkinCoordinator(snapshot.message.conversationID) },
                                    current: isCurrent, reminderDate: day)
                            }
                        } else { note("checkin.unavailable") }
                    } else { MessagingMessageContent(message: snapshot.message) }
                case .joined, .left, .renamed, .pinned, .pollResult:
                    systemLine
                case .location:
                    if let place = IMStaticLocation.read(snapshot.message) { IMStaticLocationCardView(place: place) }
                    else { note("location.unavailable") }
                case .voice:
                    // G-024 (design P1): plays in the bubble; no playback page.
                    if let voiceOwner, IMVoiceReference.read(snapshot.message) != nil {
                        NativeChannelInlineVoiceView(message: snapshot.message, owner: voiceOwner, current: isCurrent)
                    } else { note("voice.unavailable") }
                case .file:
                    if let fileOwner, let ref = IMFileReference.read(snapshot.message) {
                        openCard(label: { IMFileCardLabel(reference: ref) }, destination: {
                            IMFilePreviewView(message: snapshot.message, owner: fileOwner, current: isCurrent)
                        })
                    } else { note("file.unavailable") }
                case .video:
                    // G-024: the poster opens the player in a sheet over the chat (no pushed page); the player keeps
                    // its own explicit load and authorization checks.
                    if let videoOwner, let ref = IMVideoReference.read(snapshot.message) {
                        Button { presentsVideo = true } label: { IMVideoCardLabel(reference: ref) }
                            .buttonStyle(.cyPressable)
                            .accessibilityIdentifier("channel.video.open")
                            .cySheet(isPresented: $presentsVideo) {
                                NavigationStack {
                                    IMVideoPlaybackView(message: snapshot.message, owner: videoOwner, current: isCurrent)
                                        .toolbar {
                                            ToolbarItem(placement: .confirmationAction) {
                                                CYTextPill("action.done") { presentsVideo = false }
                                                    .accessibilityIdentifier("channel.video.done")
                                            }
                                        }
                                }
                                .presentationDetents([.large])
                                .presentationDragIndicator(.visible)
                                .preferredColorScheme(.dark)
                            }
                    } else { note("video.unavailable") }
                case .chain:
                    kindLine("type.14", symbol: "list.number")
                    verbatimBody
                    if let reference = NativeChannelChainReference(message: snapshot.message), let chainCoordinator {
                        openLink("chain.open", identifier: "ncm47.originalChain") {
                            NativeChannelChainLaunchView(makeFlow: { chainCoordinator(snapshot.message.conversationID, reference) }, current: isCurrent)
                        }
                    } else if let openExistingType {
                        openButton { if isCurrent() { openExistingType(snapshot) } }
                    } else { note("type.sourceRequired") }
                case .redPacket:
                    // Existing open path only. This restyle does not enable a payout or a new virtual-goods action.
                    kindLine("type.15", symbol: icon)
                    verbatimBody
                    if let openExistingType {
                        openButton { if isCurrent() { openExistingType(snapshot) } }
                    } else { note("type.sourceRequired") }
                case .unknown: note("type.unknown")
                }
                if let reference = snapshot.message.pollReference,
                   let owner = pollCoordinator?(snapshot.message.conversationID, reference),
                   owner.isCurrent, owner.reference == reference, owner.canRead {
                    openLink("poll.results", identifier: "ncm47.originalPollResult") {
                        GroupPollOriginalResultView(owner: owner, reference: reference, current: isCurrent)
                    }
                }
                if snapshot.editedAt != nil {
                    Label { Text("message.edited", tableName: "NativeChannelMessage") } icon: { Image(systemName: "pencil").accessibilityHidden(true) }
                        .font(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            IMRecipientPreviewRow(message: snapshot.message, input: recipientPreview)
        }
        .cyText(.body)
        .privacySensitive()
        .accessibilityIdentifier("ncm47.message.\(snapshot.id.rawValue)")
    }

    private var systemLine: some View {
        let raw = snapshot.content ?? copy("message.system")
        let shown = raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "—" : raw
        return Text(verbatim: shown)
            .font(.footnote)
            .foregroundStyle(CYDS.Tone.text2)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var verbatimBody: some View {
        if let content = snapshot.content {
            let shown = content.trimmingCharacters(in: .whitespacesAndNewlines)
            Text(verbatim: shown.isEmpty ? "—" : shown)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func kindLine(_ key: String, symbol: String) -> some View {
        Label { Text(LocalizedStringKey(key), tableName: "NativeChannelMessage") } icon: { Image(systemName: symbol).accessibilityHidden(true) }
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Text(LocalizedStringKey(key), tableName: "NativeChannelMessage"))
    }

    private func unavailable(_ key: String, symbol: String = "eye.slash", tone: Color = CYDS.Tone.text2) -> some View {
        Label(copy(key), systemImage: symbol)
            .font(.subheadline)
            .foregroundStyle(tone)
            .accessibilityLabel(Text(verbatim: copy(key)))
    }

    private func note(_ key: String) -> some View {
        Text(LocalizedStringKey(key), tableName: "NativeChannelMessage")
            .font(.subheadline)
            .foregroundStyle(CYDS.Tone.text2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func quoteRow(_ quote: NativeChannelMessageQuote) -> some View {
        let shown = quote.summary ?? placeholder(quote.state)
        return Button { if isCurrent(), quote.state == "VISIBLE" { locateOriginal(quote.id) } } label: {
            Text(verbatim: shown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "—" : shown)
                .font(.subheadline)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 12)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(CYDS.Tone.hairline)
                        .frame(width: 2)
                        .accessibilityHidden(true)
                }
        }
        .buttonStyle(.plain)
        .disabled(quote.state != "VISIBLE")
        .accessibilityLabel(Text(verbatim: shown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "—" : shown))
        .accessibilityIdentifier("ncm47.quote")
    }

    private func openButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text("type.open", tableName: "NativeChannelMessage") }
            .buttonStyle(.cy(.text, fullWidth: false))
            .accessibilityLabel(Text("type.open", tableName: "NativeChannelMessage"))
    }

    private func openLink<Destination: View>(_ key: String, identifier: String? = nil, @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            Text(LocalizedStringKey(key), tableName: "NativeChannelMessage")
        }
        .buttonStyle(.cy(.text, fullWidth: false))
        .accessibilityLabel(Text(LocalizedStringKey(key), tableName: "NativeChannelMessage"))
        .modifier(NativeChannelBubbleIdentifier(identifier: identifier))
    }

    /// Rich cards keep their own layout. The destination stays lazy. Press feedback respects Reduce Motion.
    private func openCard<Label: View, Destination: View>(@ViewBuilder label: () -> Label, @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink(destination: destination, label: label)
            .buttonStyle(.cyPressable)
    }

    private var icon: String {
        switch snapshot.kind { case .voice: return "waveform"; case .video: return "video"; case .file: return "doc"; case .location: return "mappin"; case .chain: return "list.number"; case .redPacket: return "gift"; default: return "bubble.left" }
    }
    private func copy(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(key), table: "NativeChannelMessage", locale: locale))
    }
    private func placeholder(_ state: String) -> String {
        switch state {
        case "BLOCKED": return copy("quote.blocked")
        case "RECALLED": return copy("message.recalled")
        default: return copy("message.unavailable")
        }
    }
}

private struct NativeChannelBubbleIdentifier: ViewModifier {
    let identifier: String?
    func body(content: Content) -> some View {
        if let identifier, !identifier.isEmpty { content.accessibilityIdentifier(identifier) }
        else { content }
    }
}
