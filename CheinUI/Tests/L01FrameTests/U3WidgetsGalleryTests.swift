import CheinDesign
import CoreGraphics
import Foundation
import Testing
@testable import L01Frame

// 小组件 (widgets-gallery): which previews are listed where the controls ship and where they do not, and for each widget
// its value when the account has one, its own empty text when it has none.

private let now = Date(timeIntervalSince1970: 1_798_000_000)

private func stamp(daysAgo: Int) -> String {
    let calendar = Calendar.current
    let day = calendar.date(byAdding: .day, value: -daysAgo, to: calendar.startOfDay(for: now)) ?? now
    return U3WidgetRules.stamp(day, calendar: calendar)
}

private let filled = U3WidgetValues(
    nextStop: .init(title: nil, stopName: "老码头", stopIndex: 3, stopCount: 6, mode: .orientation),
    event: .init(title: "周五夜行", startsAt: now.addingTimeInterval(2 * 60 * 60), place: "外滩"),
    roamDays: [stamp(daysAgo: 0), stamp(daysAgo: 1), stamp(daysAgo: 2), stamp(daysAgo: 5)],
    city: .init(cityName: "上海", revealed: 0.17, stamps: 18),
    community: .init(unread: 3, clubName: "外滩夜行俱乐部", clubNewPosts: 120)
)

private func face(_ preview: U3WidgetPreview, _ values: U3WidgetValues, _ lang: CheinLang = .zh) -> String {
    U3WidgetFace.text(preview, values: values, now: now, lang: lang)
}

// MARK: Listing

@Test func iOS17ListsHomeAndLockScreenOnly() {
    #expect(U3WidgetSection.listed(controlsShip: false) == [.home, .lockScreen])
    let listed = U3WidgetPreview.listed(controlsShip: false)
    #expect(listed == [.citySmall, .streakSmall, .eventMedium, .nextStopSmall, .communitySmall,
                       .eventInline, .cityCircle, .streakCircle, .nextStopRectangle])
    #expect(!listed.contains(.startRoamControl))
    #expect(!listed.contains(.ticketsControl))
}

@Test func iOS18AddsControlCenterLast() {
    #expect(U3WidgetSection.listed(controlsShip: true) == [.home, .lockScreen, .controlCenter])
    let listed = U3WidgetPreview.listed(controlsShip: true)
    #expect(listed.count == U3WidgetPreview.allCases.count)
    #expect(Array(listed.suffix(2)) == [.startRoamControl, .ticketsControl])
}

@Test func homeScreenOrderIsTwoSmallMediumTwoSmall() {
    #expect(U3WidgetPreview.listed(in: .home) == [.citySmall, .streakSmall, .eventMedium, .nextStopSmall, .communitySmall])
    #expect(U3WidgetPreview.eventMedium.size == CGSize(width: 364, height: 170))
    #expect(U3WidgetPreview.citySmall.size == CGSize(width: 170, height: 170))
    #expect(U3WidgetPreview.cityCircle.size == CGSize(width: 72, height: 72))
    #expect(U3WidgetPreview.nextStopRectangle.size == CGSize(width: 160, height: 72))
}

@Test func everyShippingWidgetHasAPreview() {
    let shown = Set(U3WidgetPreview.allCases.map(\.widget))
    #expect(shown == Set(U3ShippingWidget.allCases))
}

@Test func namesAreTheGalleryNamesIOSShows() {
    #expect(U3ShippingWidget.cityProgress.name.zh == "城市进度")
    #expect(U3ShippingWidget.roamStreak.name.zh == "漫游打卡")
    #expect(U3ShippingWidget.nextEvent.name.zh == "下一场活动")
    #expect(U3ShippingWidget.nextStop.name.zh == "下一站")
    #expect(U3ShippingWidget.community.name.zh == "消息与俱乐部")
    #expect(U3ShippingWidget.startRoam.name.zh == "开始漫游")
    #expect(U3ShippingWidget.tickets.name.zh == "我的票")
    #expect(U3ShippingWidget.community.name.en == "Messages & Club")
}

@Test func previewsScaleDownOnNarrowPhonesOnly() {
    #expect(U3WidgetGeometry.scale(available: 370) == 1)
    #expect(U3WidgetGeometry.scale(available: 364) == 1)
    #expect(abs(U3WidgetGeometry.scale(available: 343) - 343.0 / 364.0) < 0.0001)
    #expect(U3WidgetGeometry.scale(available: 0) == 1)
}

// MARK: Value versus empty text, per widget

@Test func cityProgressShowsTheLitShareOrThePassportEntry() {
    #expect(face(.citySmall, filled) == "已点亮 17%")
    #expect(face(.cityCircle, filled) == "已点亮 17%")
    let stampsOnly = U3WidgetValues(city: .init(cityName: nil, revealed: nil, stamps: 4))
    #expect(face(.citySmall, stampsOnly) == "4 枚护照印章")
    #expect(face(.cityCircle, stampsOnly) == "城市护照")
    #expect(face(.citySmall, .empty) == "城市护照")
    #expect(face(.cityCircle, .empty) == "城市护照")
    #expect(U3WidgetFace.hasValue(.citySmall, values: filled, now: now))
    #expect(!U3WidgetFace.hasValue(.citySmall, values: .empty, now: now))
}

@Test func roamStreakReadsTheStreakAndTheWalkedDays() {
    #expect(face(.streakSmall, filled) == "连续漫游 3 天，近 35 天漫游 4 天")
    #expect(face(.streakCircle, filled) == "连续漫游 3 天，近 7 天漫游 4 天")
    #expect(face(.streakSmall, .empty) == "连续漫游 0 天，近 35 天漫游 0 天")
    #expect(face(.streakSmall, .empty, .en) == "Roam streak 0 days. Walked 0 of the last 35 days.")
    #expect(U3WidgetRules.walked(filled.roamDays, last: 35, now: now) == 4)
    #expect(U3WidgetFace.hasValue(.streakSmall, values: filled, now: now))
    #expect(!U3WidgetFace.hasValue(.streakSmall, values: .empty, now: now))
}

@Test func smallStreakGridIsFiveWeekRowsOfSevenDays() {
    var calendar = Calendar.current
    calendar.firstWeekday = 2
    let rows = U3WidgetRules.streakRows(now: now, weeks: 5)
    #expect(rows.count == 5)
    #expect(rows.allSatisfy { $0.count == 7 })
    // First column is Monday in every row.
    #expect(rows.allSatisfy { calendar.component(.weekday, from: $0[0]) == 2 })
    // Rows go oldest week first, one week apart; each row runs day by day.
    for index in 1..<rows.count {
        #expect(calendar.dateComponents([.day], from: rows[index - 1][0], to: rows[index][0]).day == 7)
    }
    #expect(calendar.dateComponents([.day], from: rows[0][0], to: rows[0][6]).day == 6)
    // Today is in the last row, and no cell of the earlier rows is after today.
    let today = calendar.startOfDay(for: now)
    #expect(rows[4].contains(today))
    #expect(!rows[0..<4].joined().contains { $0 >= today })
}

@Test func zeroDaysStillFitsAndDrawsAnEmptyGrid() {
    let empty = U3WidgetValues(roamDays: [])
    #expect(U3WidgetRules.streak(empty.roamDays, now: now) == 0)
    let cells = U3WidgetRules.streakRows(now: now, weeks: U3StreakSmallMetrics.weeks).joined()
    let walked = Set(empty.roamDays)
    #expect(cells.count == 35)
    #expect(!cells.contains { walked.contains(U3WidgetRules.stamp($0, calendar: .current)) })
    for box in U3StreakSmallMetrics.boxes {
        for size in U3StreakSmallMetrics.TextSize.allCases {
            #expect(U3StreakSmallMetrics.height(box: box, size: size) <= box)
        }
    }
}

@Test func streakGridFitsEverySmallWidgetSize() {
    #expect(U3StreakSmallMetrics.boxes == [138, 126, 123, 116])
    for box in U3StreakSmallMetrics.boxes {
        for size in U3StreakSmallMetrics.TextSize.allCases {
            let cell = U3StreakSmallMetrics.cell(box: box, size: size)
            #expect(cell >= 5)
            #expect(cell <= 10)
            #expect(U3StreakSmallMetrics.height(box: box, size: size) <= box)
            #expect(7 * cell + 6 * U3StreakSmallMetrics.gap <= box)
        }
    }
    #expect(U3StreakSmallMetrics.cell(box: 138, size: .large) == 10)
    #expect(U3StreakSmallMetrics.cell(box: 138, size: .xLarge) == 10)
    #expect(U3StreakSmallMetrics.cell(box: 126, size: .large) == 9)
    #expect(U3StreakSmallMetrics.cell(box: 126, size: .xLarge) == 8)
    #expect(U3StreakSmallMetrics.cell(box: 116, size: .large) == 7)
    #expect(U3StreakSmallMetrics.cell(box: 116, size: .xLarge) == 6)
    // The layout's own rule: with no limit the cell is 10, and the width can limit it too.
    #expect(U3StreakSmallMetrics.side(width: nil, height: nil, rows: 5, columns: 7, gap: 3, maxCell: 10) == 10)
    #expect(U3StreakSmallMetrics.side(width: 53, height: nil, rows: 5, columns: 7, gap: 3, maxCell: 10) == 5)
}

@Test func otherSmallWidgetsFitEveryBoxAtLargeAndXLarge() {
    #expect(U3SmallWidgetMetrics.smallest == 116)
    for box in U3StreakSmallMetrics.boxes {
        for size in U3StreakSmallMetrics.TextSize.allCases {
            let lines = U3SmallWidgetMetrics.nextStopLines(box: box, size: size)
            #expect(U3SmallWidgetMetrics.nextStop(size, nameLines: lines) <= box)
            let heading = U3SmallWidgetMetrics.communityShowsHeading(box: box, size: size)
            #expect(U3SmallWidgetMetrics.community(size, heading: heading) <= box)
            #expect(U3SmallWidgetMetrics.cityRing(box: box, size: size) >= 60)
            #expect(U3SmallWidgetMetrics.cityPassport(size) <= box)
            #expect(U3SmallWidgetMetrics.cityStamps(size) <= box)
        }
    }
    // The table in U3WidgetsGalleryData.swift.
    #expect(U3SmallWidgetMetrics.nextStop(.large, nameLines: 2) == 113)
    #expect(U3SmallWidgetMetrics.nextStop(.xLarge, nameLines: 2) == 128)
    #expect(U3SmallWidgetMetrics.nextStop(.xLarge, nameLines: 1) == 104)
    #expect(U3SmallWidgetMetrics.nextStopLines(box: 138, size: .xLarge) == 2)
    #expect(U3SmallWidgetMetrics.nextStopLines(box: 116, size: .xLarge) == 1)
    #expect(U3SmallWidgetMetrics.nextStopLines(box: 116, size: .large) == 2)
    #expect(U3SmallWidgetMetrics.community(.large, heading: true) == 112)
    #expect(U3SmallWidgetMetrics.community(.xLarge, heading: true) == 123)
    #expect(U3SmallWidgetMetrics.community(.xLarge, heading: false) == 96)
    #expect(!U3SmallWidgetMetrics.communityShowsHeading(box: 116, size: .xLarge))
    #expect(U3SmallWidgetMetrics.communityShowsHeading(box: 123, size: .xLarge))
    #expect(U3SmallWidgetMetrics.cityRing(box: 116) == 72)
    #expect(U3SmallWidgetMetrics.cityRing(box: 116, size: .xLarge) == 66)
    #expect(U3SmallWidgetMetrics.cityRing(box: 138) == 76)
    #expect(U3SmallWidgetMetrics.cityPassport(.xLarge) == 112)
    #expect(U3SmallWidgetMetrics.passport(.xLarge) == 81)
}

@Test func streakThatEndedYesterdayStillCounts() {
    #expect(U3WidgetRules.streak([stamp(daysAgo: 1), stamp(daysAgo: 2)], now: now) == 2)
    #expect(U3WidgetRules.streak([stamp(daysAgo: 2)], now: now) == 0)
}

@Test func nextActivityShowsItsTitleOrItsEmptyLine() {
    #expect(face(.eventMedium, filled) == "周五夜行")
    #expect(face(.eventInline, filled) == "周五夜行")
    #expect(face(.eventMedium, .empty) == "暂无即将开始的活动")
    #expect(face(.eventInline, .empty, .en) == "No upcoming activity")
    // Three hours after its start the widget lets it go.
    let gone = U3WidgetValues(event: .init(title: "周五夜行", startsAt: now.addingTimeInterval(-3 * 60 * 60 - 1), place: nil))
    #expect(face(.eventMedium, gone) == "暂无即将开始的活动")
    #expect(!U3WidgetFace.hasValue(.eventMedium, values: gone, now: now))
}

@Test func nextActivityCountsDownInsideADay() throws {
    let event = try #require(filled.event)
    #expect(U3WidgetRules.when(event, now: now) == .countdown)
    #expect(U3WidgetRules.countdown(from: now, to: event.startsAt) == "2:00:00")
    #expect(U3WidgetRules.countdown(from: now, to: now.addingTimeInterval(65)) == "1:05")
    let later = U3WidgetValues.Event(title: "x", startsAt: now.addingTimeInterval(2 * 24 * 60 * 60), place: nil)
    #expect(U3WidgetRules.when(later, now: now) == .date)
    let started = U3WidgetValues.Event(title: "x", startsAt: now.addingTimeInterval(-60), place: nil)
    #expect(U3WidgetRules.when(started, now: now) == .started)
}

@Test func nextStopShowsTheStopOrThePassportEntry() {
    #expect(face(.nextStopSmall, filled) == "下一站 老码头")
    #expect(face(.nextStopRectangle, filled, .en) == "Next stop 老码头")
    #expect(face(.nextStopSmall, .empty) == "城市护照")
    #expect(face(.nextStopRectangle, .empty) == "城市护照")
    #expect(U3WidgetRules.fraction(3, 6) == "3/6")
    #expect(U3WidgetRules.fraction(nil, 6) == "—")
    #expect(U3WidgetRules.progress(3, 6) == 0.5)
    #expect(U3WidgetRules.progress(3, nil) == nil)
}

@Test func communityShowsItsCountersOrZero() {
    #expect(face(.communitySmall, filled) == "未读消息 3, 本周动态 99+")
    #expect(face(.communitySmall, .empty) == "未读消息 0, 本周动态 0")
    #expect(U3WidgetFace.hasValue(.communitySmall, values: filled, now: now))
    #expect(!U3WidgetFace.hasValue(.communitySmall, values: .empty, now: now))
}

@Test func controlsReadTheirNames() {
    #expect(face(.startRoamControl, .empty) == "开始漫游")
    #expect(face(.ticketsControl, .empty, .en) == "My Tickets")
}

@Test func valuesClampLikeTheStoredSections() {
    let city = U3WidgetValues.City(cityName: nil, revealed: 1.4, stamps: -2)
    #expect(city.revealed == 1)
    #expect(city.stamps == 0)
    let community = U3WidgetValues.Community(unread: -1, clubName: nil, clubNewPosts: nil)
    #expect(community.unread == 0)
}

// MARK: Source

@MainActor @Test func signedOutLiveProviderShowsEmptyFaces() {
    final class SignedOut: U3WidgetsGalleryData {
        func u3WidgetValues(now: Date) -> U3WidgetValues? { nil }
    }
    let values = U3WidgetsGallerySource.values(live: SignedOut(), samplesAllowed: true, state: "normal", now: now)
    #expect(values == .empty)
}

@MainActor @Test func liveProviderValuesWinOverSamples() {
    final class Filled: U3WidgetsGalleryData {
        func u3WidgetValues(now: Date) -> U3WidgetValues? { filled }
    }
    let values = U3WidgetsGallerySource.values(live: Filled(), samplesAllowed: true, state: "normal", now: now)
    #expect(values == filled)
}

@MainActor @Test func emptyPictureStateAndReleaseShowEmptyFaces() {
    #expect(U3WidgetsGallerySource.values(live: nil, samplesAllowed: true, state: "empty", now: now) == .empty)
    #expect(U3WidgetsGallerySource.values(live: nil, samplesAllowed: false, state: "normal", now: now) == .empty)
}

@Test func catalogueListsThePictureStates() {
    let page = L01Frame.pages.first { $0.id == "widgets-gallery" }
    #expect(page?.title == "小组件")
    #expect(page?.states == ["normal", "empty", "widget-howto"])
}

// MARK: Black, white and grey (ui-3 12-23)

/// A day not walked is the primary colour at 0.12 to 0.15, and today's fill sits inside its outline, as the widget.
@Test func streakCellsTellWalkedDaysByOpacity() {
    #expect(U3StreakCell.notWalkedOpacity >= 0.12)
    #expect(U3StreakCell.notWalkedOpacity <= 0.15)
    #expect(U3StreakCell.todayInset == 2)
}
