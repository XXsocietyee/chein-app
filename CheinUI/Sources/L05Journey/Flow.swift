import SwiftUI
import CheinDesign

struct L05Frame {
    var pageID: String
    var state: String
}

public struct L05JourneyFlow: View {
    @State private var stack: [L05Frame]
    @State private var cityID: String
    @State private var badgeIndex: Int
    @State private var toast: CheinCopy?

    public init(pageID: String, state: String = "normal", cityID: String = "sh", badgeIndex: Int = 0) {
        _stack = State(initialValue: [L05Frame(pageID: pageID, state: state)])
        _cityID = State(initialValue: cityID)
        _badgeIndex = State(initialValue: badgeIndex)
    }

    public var body: some View {
        let index = stack.index(before: stack.endIndex)
        page(stack[index].pageID, state: binding(index))
            .id(stack[index].pageID)
            .environment(\.l05, bridge)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .l05Toast($toast)
            .animation(CheinMotion.push, value: stack.count)
    }

    private var bridge: L05Bridge {
        L05Bridge(
            open: { raw in
                stack.append(L05Frame(pageID: CheinLink.to(raw), state: "normal"))
            },
            back: {
                if stack.count > 1 { stack.removeLast() }
            },
            swap: { raw in
                let id = CheinLink.to(raw)
                let last = stack.count - 1
                guard stack[last].pageID != id else { return }
                stack[last].pageID = id
                stack[last].state = "normal"
            },
            cityID: cityID,
            badgeIndex: badgeIndex,
            chooseCity: { cityID = $0 },
            chooseBadge: { badgeIndex = $0 },
            notice: { toast = $0 },
            isRoot: stack.count <= 1
        )
    }

    private func binding(_ index: Int) -> Binding<String> {
        Binding(
            get: { stack[index].state },
            set: { stack[index].state = $0 }
        )
    }

    @ViewBuilder
    private func page(_ id: String, state: Binding<String>) -> some View {
        switch id {
        case "journey-report": JourneyReportPage(state: state)
        case "journey-landing": JourneyLandingPage(state: state)
        case "journey-seats": JourneySeatsPage(state: state)
        case "journey-promo": JourneyPromoPage(state: state)
        case "journey-settle": JourneySettlePage(state: state)
        case "journey-xmas": JourneyXmasPage(state: state)
        case "journey-xmas-city": JourneyXmasCityPage(state: state)
        case "p3-badge-wall": BadgeWallPage(state: state)
        case "p3-badge-3d": Badge3DPage(state: state)
        case "p3-stamp-album": StampAlbumPage(state: state)
        case "p3-stamp-camera": StampCameraPage(state: state)
        case "p3-object-cards": ObjectCardsPage(state: state)
        default: L05ExternalPage(pageID: id)
        }
    }
}

struct L05ExternalPage: View {
    let pageID: String

    var body: some View {
        L05Screen(title: L05Outside.title(pageID)) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L05Text(
                    copy: CheinCopy(zh: "已打开这一页", en: "This page is open"),
                    style: .title3,
                    weight: .semibold
                )
                L05Text(
                    copy: CheinCopy(zh: "它属于别的分区，从这里返回。", en: "It lives in another section. Go back from here."),
                    style: .body,
                    color: CheinColor.textSecondary
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            Spacer(minLength: 0)
        }
    }
}

#Preview("Report") {
    L05JourneyFlow(pageID: "journey-report")
}

#Preview("Invite") {
    L05JourneyFlow(pageID: "journey-landing", state: "claimed")
}

#Preview("Christmas") {
    L05JourneyFlow(pageID: "journey-xmas")
}

#Preview("Album") {
    L05JourneyFlow(pageID: "p3-badge-wall")
}
