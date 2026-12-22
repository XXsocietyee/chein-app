import AppIntents
import SwiftUI
import WidgetKit

/// Components r1 (C2): iOS 18 Control Center / Lock Screen / Action button controls. Each one opens the app on
/// a native page through `QuestControlRouteIntent` (开始漫游 → the 漫游 tab, 我的票 → the ticket list).
@available(iOS 18.0, *)
struct QuestStartRoamControl: ControlWidget {
    static let kind = "QuestStartRoamControl"
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: QuestControlRouteIntent(route: .roam)) {
                Label("widget.control.roam", systemImage: "figure.walk")
            }
        }
        .displayName("widget.control.roam")
        .description("widget.control.roam.description")
    }
}

/// sys-shortcuts (12-22): was 打卡 / 签到 and already opened the ticket list, so it is named for what it opens: 我的票.
/// The type name and `kind` stay as they were, so a control the person already placed keeps working.
@available(iOS 18.0, *)
struct QuestCheckInControl: ControlWidget {
    static let kind = "QuestCheckInControl"
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: QuestControlRouteIntent(route: .checkIn)) {
                Label("widget.control.tickets", systemImage: "ticket")
            }
        }
        .displayName("widget.control.tickets")
        .description("widget.control.tickets.description")
    }
}
