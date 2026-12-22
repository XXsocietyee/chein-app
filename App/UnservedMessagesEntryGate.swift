import CheinRoute

/// 1.0 entries of the messages, channels, friends and clubs features the server does not serve
/// (`CheinUnservedFeature`). Each answer has a pure form that takes the switch as a value, for tests.
enum UnservedMessagesEntryGate {
    /// Club page channel tools desk: every read on it calls an unserved channel route
    /// (audit log, roles, moderation, webhooks, sign-up lists, voice/video/file media).
    static var showsChannelToolsDesk: Bool {
        showsChannelToolsDesk(
            management: CheinUnservedFeature.channelManagement.isShown,
            moderation: CheinUnservedFeature.channelModeration.isShown,
            webhooks: CheinUnservedFeature.webhooks.isShown,
            signUpLists: CheinUnservedFeature.chatSignUpLists.isShown,
            media: CheinUnservedFeature.voiceVideoFileMessages.isShown
        )
    }

    static func showsChannelToolsDesk(management: Bool, moderation: Bool, webhooks: Bool, signUpLists: Bool, media: Bool) -> Bool {
        management || moderation || webhooks || signUpLists || media
    }

    /// Chat controls: the join-request / admission section (api/join-request/*, api/channels/{id}).
    static func showsAdmission(entry: Bool) -> Bool {
        showsAdmission(entry: entry, managementShown: CheinUnservedFeature.channelManagement.isShown)
    }

    static func showsAdmission(entry: Bool, managementShown: Bool) -> Bool {
        entry && managementShown
    }

    /// Message detail: the moderation governance notice that opens appeals.
    static var showsModerationAppeals: Bool { CheinUnservedFeature.channelModeration.isShown }

    /// Club channels page: the Discord-like directory read (api/guilds/1/{id}/channels) sent on open.
    static var loadsChannelDirectory: Bool { CheinUnservedFeature.channelManagement.isShown }

    /// Native channel chat composer: video, voice and file items.
    static var showsMediaComposer: Bool { CheinUnservedFeature.voiceVideoFileMessages.isShown }

    /// Native channel chat: 接龙 in the composer and the open link on a received sign-up list.
    static var showsSignUpLists: Bool { CheinUnservedFeature.chatSignUpLists.isShown }

    /// Native channel chat: the notify-pref / unread-summary read started on open.
    static var loadsChannelReadMarks: Bool { CheinUnservedFeature.readMarks.isShown }
}
