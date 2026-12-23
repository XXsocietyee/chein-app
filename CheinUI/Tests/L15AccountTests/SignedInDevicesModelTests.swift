import CheinDesign
import Foundation
import Testing
@testable import L15Account

// st-devices (ui1-settings B1): grouping, time wording and the merged mini-program sign-out.

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    return calendar
}()

private func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

private let now = at(2026, 12, 22, 18)

private func device(_ id: String, _ name: String?, _ kind: SignedInDeviceKind, last: Date?, current: Bool = false) -> SignedInDevice {
    SignedInDevice(id: id, name: name, kind: kind, system: nil, signedInAt: nil, lastActiveAt: last, current: current)
}

@Test func thisPhoneIsTheHeaderAndMiniProgramSessionsAreOneRow() {
    let list = [
        device("mp-1", nil, .miniProgram, last: at(2026, 12, 19, 12)),
        device("d-this", "iPhone 17", .app, last: now, current: true),
        device("d-15", "iPhone 15", .app, last: at(2026, 12, 22, 15)),
        device("mp-2", nil, .miniProgram, last: at(2026, 12, 21, 20)),
        device("x", nil, .unknown, last: at(2026, 12, 1, 12)),
        device("mp-3", nil, .miniProgram, last: nil)
    ]
    let parts = SignedInDevicesModel.split(list)
    #expect(parts.current?.id == "d-this")
    #expect(parts.rows.map(\.id) == [SignedInDevicesModel.miniProgramRowID, "d-15", "x"])
    #expect(parts.rows[0].deviceIDs == ["mp-1", "mp-2", "mp-3"])
    #expect(parts.rows[0].lastActiveAt == at(2026, 12, 21, 20))
    #expect(parts.rows[2].kind == .unknown)
    #expect(SignedInDevicesModel.rowCount(list) == 4)
    #expect(SignedInDevicesModel.name(parts.rows[2]).zh == "未知设备")
    #expect(SignedInDevicesModel.name(parts.rows[0]).zh == "微信小程序")
}

@Test func aNamelessAppSessionIsAnUnknownDevice() {
    let parts = SignedInDevicesModel.split([device("a", nil, .app, last: nil)])
    #expect(parts.current == nil)
    #expect(parts.rows.first?.kind == .unknown)
    #expect(SignedInDevicesModel.rowCount([device("a", nil, .app, last: nil)]) == 1)
}

@Test func timesAreHoursThenYesterdayThenTheDate() {
    #expect(SignedInDevicesModel.since(now, now: now, calendar: calendar).zh == "1 小时内")
    #expect(SignedInDevicesModel.since(now.addingTimeInterval(3600), now: now, calendar: calendar).zh == "1 小时内")
    #expect(SignedInDevicesModel.since(at(2026, 12, 22, 15), now: now, calendar: calendar).zh == "3 小时前")
    #expect(SignedInDevicesModel.since(at(2026, 12, 22, 15), now: now, calendar: calendar).en == "3 h ago")
    #expect(SignedInDevicesModel.since(at(2026, 12, 21, 23), now: now, calendar: calendar).zh == "昨天")
    #expect(SignedInDevicesModel.since(at(2026, 12, 1, 12), now: now, calendar: calendar).zh == "12月1日")
    #expect(SignedInDevicesModel.since(at(2026, 12, 1, 12), now: now, calendar: calendar).en == "Dec 1")
    #expect(SignedInDevicesModel.since(at(2025, 11, 30, 12), now: now, calendar: calendar).zh == "2025年11月30日")
    #expect(SignedInDevicesModel.since(at(2025, 11, 30, 12), now: now, calendar: calendar).en == "Nov 30, 2025")
}

@Test func mergedRowSaysHowManySignIns() {
    let row = SignedInDevicesModel.split([
        device("mp-1", nil, .miniProgram, last: at(2026, 12, 21, 20)),
        device("mp-2", nil, .miniProgram, last: nil),
        device("mp-3", nil, .miniProgram, last: nil)
    ]).rows[0]
    #expect(SignedInDevicesModel.detail(row, now: now, calendar: calendar)?.zh == "3 次登录 · 昨天")
    let single = SignedInDevicesModel.split([device("mp-1", nil, .miniProgram, last: nil)]).rows[0]
    #expect(SignedInDevicesModel.detail(single, now: now, calendar: calendar) == nil, "no time from the server: nothing is invented")
}

@Test func currentLinesLeaveOutWhatTheServerDidNotSend() {
    let bare = SignedInDevice(id: "a", name: nil, kind: .app, system: nil, signedInAt: nil, lastActiveAt: nil, current: true)
    #expect(SignedInDevicesModel.currentLines(bare, now: now, calendar: calendar).map(\.zh) == ["未知设备", "本机"])
    let full = SignedInDevice(id: "a", name: "iPhone 17", kind: .app, system: "iOS 27.0", signedInAt: at(2026, 12, 2, 9), lastActiveAt: now, current: true)
    #expect(SignedInDevicesModel.currentLines(full, now: now, calendar: calendar).map(\.zh) == ["iPhone 17", "iOS 27.0", "12月2日登录", "本机"])
}

@Test func mergedSignOutStopsAtTheFirstErrorAndCountsWhatIsLeft() async {
    var calls: [String] = []
    let outcome = await SignedInDevicesModel.revokeEach(["mp-1", "mp-2", "mp-3"]) { id in
        calls.append(id)
        return id == "mp-2" ? .failed : .revoked(1)
    }
    #expect(calls == ["mp-1", "mp-2"])
    #expect(outcome.ended == ["mp-1"])
    #expect(outcome.stopped == .failed)
    #expect(outcome.left == 2)
    #expect(SignedInDevicesModel.leftLine(outcome.left, because: .failed).zh == "还有 2 个小程序登录未退出")
}

@Test func mergedSignOutTreatsNotFoundAsGone() async {
    let outcome = await SignedInDevicesModel.revokeEach(["mp-1", "mp-2"]) { id in id == "mp-1" ? .notFound : .revoked(1) }
    #expect(outcome.ended == ["mp-1", "mp-2"])
    #expect(outcome.stopped == nil)
    #expect(outcome.left == 0)
}

@Test func aListWithoutThisPhoneIsNotUsable() {
    #expect(SignedInDevicesModel.isUsable([]) == false)
    #expect(SignedInDevicesModel.isUsable([device("a", "iPhone 15", .app, last: nil)]) == false)
    #expect(SignedInDevicesModel.isUsable([device("me", "iPhone 17", .app, last: nil, current: true)]))
}

@Test func rateLimitedMergedLineUsesTheAppsWords() {
    #expect(SignedInDevicesModel.leftLine(2, because: .rateLimited).zh == "操作过于频繁，请稍后重试。还有 2 个小程序登录未退出")
    #expect(SignedInDevicesModel.leftLine(1, because: .rateLimited).en == "Too many requests. Try again shortly. 1 mini-program sign-in still active")
}

@Test func thisPhoneReadsAsTheHTMLWritesIt() {
    #expect(SignedInDevicesModel.thisPhone == CheinCopy(zh: "本机", en: "This phone"))
}
