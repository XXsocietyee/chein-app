import CheinRoute

/// 1.0: what the messages lane draws for features the server does not serve (`CheinUnservedFeature`).
/// Every function takes the switch as a value (defaulting to the real one) so tests cover both answers.
enum L06UnservedGate {
    /// Composer mic toggle, hold-to-talk bar and the plus menu's 语音 item.
    static func showsVoice(_ shown: Bool = CheinUnservedFeature.voiceVideoFileMessages.isShown) -> Bool { shown }

    /// The `voice` route state opens the composer in voice mode only while voice messages are shown.
    static func startsInVoice(state: String, voiceShown: Bool = CheinUnservedFeature.voiceVideoFileMessages.isShown) -> Bool {
        state == "voice" && voiceShown
    }

    /// Plus menu item ids, in order: voice is left out while hidden.
    static func plusItems(voiceShown: Bool = CheinUnservedFeature.voiceVideoFileMessages.isShown) -> [String] {
        let served = ["photo", "camera", "location", "route"]
        return voiceShown ? served + ["voice"] : served
    }

    /// Status under one's own last bubble: 已读 only while read marks are shown, otherwise 已送达.
    static func showsReadMark(read: Bool, readMarksShown: Bool = CheinUnservedFeature.readMarks.isShown) -> Bool {
        read && readMarksShown
    }

    /// Conversation row 已读 pill.
    static func showsReadPill(mineLast: Bool, lastRead: Bool, readMarksShown: Bool = CheinUnservedFeature.readMarks.isShown) -> Bool {
        mineLast && lastRead && readMarksShown
    }

    /// Outbox delivery pill: a read message shows as delivered while read marks are hidden.
    static func delivery(_ delivery: L06IMListDelivery?, readMarksShown: Bool = CheinUnservedFeature.readMarks.isShown) -> L06IMListDelivery? {
        if delivery == .read && !readMarksShown { return .delivered }
        return delivery
    }

    /// Group notice 编辑 → channel-info (channel settings).
    static func showsChannelSettings(owner: Bool, managementShown: Bool = CheinUnservedFeature.channelManagement.isShown) -> Bool {
        owner && managementShown
    }

    /// im-new 扫码添加好友 cell.
    static func showsScanAddFriend(_ friendsShown: Bool = CheinUnservedFeature.friends.isShown) -> Bool { friendsShown }

    /// im-new top group: 新建群聊 (sample only) and 扫码添加好友. Not drawn when it would hold no cell.
    static func showsPeopleTopGroup(live: Bool, friendsShown: Bool = CheinUnservedFeature.friends.isShown) -> Bool {
        !live || friendsShown
    }
}
