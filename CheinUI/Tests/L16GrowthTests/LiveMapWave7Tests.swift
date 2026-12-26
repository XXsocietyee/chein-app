import CheinDesign
import CheinRoute
import Testing
@testable import L16Growth

/// Reports, appeals, invitations, the board and new badges: what the server sent, in both languages.
@MainActor
@Suite struct LiveMapWave7Tests {
    private func hasChinese(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
    }

    // MARK: reasons and states

    /// A live report offers the server's reasons, and each is sent as its own code: a danger never as 其他.
    @Test func everyServerReasonHasItsOwnCode() {
        let codes = L16Library.serverReasons.map { CheinReportReason.matching($0.0.zh) }
        #expect(codes.count == CheinReportReason.allCases.count)
        #expect(Set(codes).count == codes.count)
        #expect(Array(codes.prefix(3)) == [.dangerous, .minorSafety, .selfHarm])
        #expect(codes.last == .other)
    }

    /// The emergency line stands under the three reasons where a person may be in danger, and only there.
    @Test func onlyADangerNamesTheEmergencyNumber() {
        let warned = L16Library.serverReasons.map { $0.2 != nil }
        #expect(warned.count == 13)
        #expect(Array(warned.prefix(3)) == [true, true, true])
        #expect(!warned.dropFirst(3).contains(true))
        for reason in L16Library.serverReasons.prefix(3) {
            #expect(reason.2?.zh.contains("110") == true)
            #expect(reason.2?.en.contains("110") == true)
        }
    }

    @Test func everyKnownWordOfTheServerHasEnglish() {
        for reason in L16Library.serverReasons {
            let copy = L16LiveMap.reason(reason.0.zh)
            #expect(copy.zh == reason.0.zh)
            #expect(!hasChinese(copy.en), "\(copy.zh)")
        }
        for status in ["已受理", "已先行垫付", "处理中", "已处理", "已关闭", "状态待确认"] {
            let copy = L16LiveMap.complaintStatus(status)
            #expect(copy.zh == status)
            #expect(!hasChinese(copy.en), "\(status)")
        }
        // A new state is shown as sent, never as one of ours.
        #expect(L16LiveMap.complaintStatus("待补充材料").zh == "待补充材料")
        #expect(L16LiveMap.event("外滩夜行").en == "外滩夜行")
        #expect(L16LiveMap.event(nil).en == "Untitled event")
    }

    // MARK: stamps

    /// A clock that cannot be read leaves the day; the day is never dropped with it.
    @Test func aStampWithoutAReadableClockKeepsItsDay() {
        #expect(L16ReportDate.moment("2026-12-09 24:00")?.zh == "12月9日")
        #expect(L16ReportDate.moment("2026-12-09 12:60")?.en == "Dec 9")
        #expect(L16ReportDate.full("2026-12-09 24:00").en == "Dec 9, 2026")
        #expect(L16ReportDate.full("2026-12-09").en == "Dec 9, 2026")
        #expect(L16ReportDate.moment("2026-12-09 9:05")?.en == "Dec 9, 09:05")
    }

    @Test func onlyARealDayIsNamed() {
        #expect(L16ReportDate.day("2026-01-31") == CheinCopy(zh: "1月31日", en: "Jan 31"))
        for stamp in ["", "26-12-09", "2026-00-09", "2026-12-32", "2026/12/09", "2026-12"] {
            #expect(L16ReportDate.day(stamp) == nil, "\(stamp)")
        }
    }

    // MARK: a report

    private func report(eta: String?, decided: Bool, reason: String? = nil) -> L16Report {
        L16LiveMap.report(L16LiveReport(id: "1", targetKey: "MEMBER", reason: reason, stageKey: decided ? "RESOLVED" : "TRIAGED",
                                        created: nil, eta: eta, decided: decided, decision: nil, description: nil, timeline: []))
    }

    @Test func theDueDayIsWrittenInTheReadersLanguage() {
        let open = report(eta: "2026-12-12 18:00", decided: false, reason: "诈骗")
        #expect(open.eta?.en == "Decision due Dec 12, 18:00")
        #expect(open.eta?.zh == "2026-12-12 18:00 前给出结论")
        #expect(open.heading(.en) == "User report · Fraud")
        // Not readable: as sent, and the list's short form is left away.
        let odd = report(eta: "next week", decided: false)
        #expect(odd.eta?.en == "Decision due next week")
        #expect(odd.due == nil)
        // Decided: nothing is due any more.
        #expect(report(eta: "2026-12-12 18:00", decided: true).eta == nil)
        #expect(report(eta: "2026-12-12 18:00", decided: true).due == nil)
    }

    @Test func theStepsOfAReportReadInEnglish() {
        let events = [
            L16LiveReportEvent(stageKey: "SUBMITTED", note: "Received", time: "2026-12-02 21:14"),
            L16LiveReportEvent(stageKey: "INVESTIGATING", note: nil, time: "2026-12-03 09:00"),
            L16LiveReportEvent(stageKey: "APPEALED", note: nil, time: nil),
        ]
        let nodes = ReportDetailPage.liveNodes(events, created: "2026-12-02 21:14", lang: .en)
        #expect(nodes.map(\.title) == ["Report submitted", "Moved to “Under investigation”", "Appeal submitted"])
        #expect(nodes.map(\.time) == ["Dec 2, 2026, 21:14", "Dec 3, 2026, 09:00", ""])
        // The note of the first event belongs to 举报已提交, which stands there once.
        #expect(nodes[0].note == "Received")
        // Before the first event of the server the report is submitted already.
        let bare = ReportDetailPage.liveNodes([], created: "2026-12-02 21:14", lang: .zh)
        #expect(bare == [L16RepNode(title: "举报已提交", time: "2026-12-02 21:14")])
    }

    // MARK: appeals

    private func appeal(kind: String = "appeal", node: Int? = nil, status: String = "open", topic: String? = "外滩夜行",
                        created: String? = "2026-12-06 20:14:00") -> L16AppealItem {
        L16LiveMap.appeal(L16LiveAppeal(id: "1", kindKey: kind, node: node, statusKey: status, topicName: topic, created: created,
                                        sessionID: nil))
    }

    @Test func anAppealNamesItsThemeAndDay() {
        #expect(appeal().sub == CheinCopy(zh: "外滩夜行 · 12月6日", en: "外滩夜行 · Dec 6"))
        // What was not sent, or cannot be read, leaves no mark behind.
        #expect(appeal(topic: "").sub == CheinCopy(zh: "12月6日", en: "Dec 6"))
        #expect(appeal(created: nil).sub.zh == "外滩夜行")
        #expect(appeal(created: "soon").sub.en == "外滩夜行")
        #expect(appeal(topic: nil, created: nil).sub.zh.isEmpty)
        #expect(appeal().session.isEmpty)
    }

    @Test func anAppealIsDecidedOnlyByADecision() {
        #expect(!appeal().decided)
        #expect(appeal().result == nil)
        #expect(appeal(status: "accepted").result?.en == "Upheld")
        #expect(appeal(status: "rejected").result?.en == "Not upheld")
        #expect(appeal(status: "rejected").decided)
    }

    @Test func anAppealSaysWhatItIsAbout() {
        #expect(appeal(node: 3).title.zh == "计分申诉 · 第 3 个节点")
        #expect(appeal().title.en == "Score appeal")
        #expect(appeal(kind: "dispute", node: 3).title.en == "Score dispute")
    }

    // MARK: invitations and the board

    @Test func aJoinTimeIsShownOnlyAsItCame() {
        func when(_ joined: String?) -> CheinCopy {
            L16LiveMap.invitePerson(L16LiveInvitee(id: "1", name: nil, avatarURL: "", joinedAt: joined, reward: .notSynced)).when
        }
        #expect(when("2026-12-09T20:14:05") == CheinCopy(zh: "12月9日 20:14", en: "Dec 9, 20:14"))
        #expect(when("2026-13-09T20:14:05").en == "2026-13-09 20:14")
        #expect(when(nil).zh.isEmpty)
    }

    /// A board that does not say who I am marks nobody, also not a row without a member id.
    @Test func noRowIsMineWithoutMyMemberID() {
        let rows = [
            L16LiveBoardRow(rank: 1, name: "城", avatarURL: nil, points: 10, memberID: nil),
            L16LiveBoardRow(rank: 2, name: "街", avatarURL: nil, points: 9, memberID: "43"),
        ]
        let unknown = L16LiveMap.boardRows(L16LiveBoard(rows: rows, myRank: 2, myPoints: 9))
        #expect(unknown.map(\.mine) == [false, false])
        let below = L16LiveMap.boardRows(L16LiveBoard(rows: rows, myRank: 57, myPoints: 1, myMemberID: "99"))
        #expect(below.map(\.mine) == [false, false])
    }

    // MARK: badges

    private func growth(_ codes: [String], experience: Int? = 0) -> L16LiveGrowth {
        let badges = codes.map { code in
            L16LiveBadge(code: code, name: "n-" + code, nameEn: nil, iconURL: nil, earnedAt: "", about: nil, condition: nil, group: "")
        }
        return L16LiveGrowth(nickname: nil, avatarURL: nil, level: nil, experience: experience, points: 0, badgeCount: codes.count,
                             completedTopics: 0, mileageKm: 0, streakDays: nil, pointsRank: nil, badges: badges)
    }

    /// The read before had no growth record, so it had no badge list either: old badges are not celebrated as new.
    @Test func badgesAfterAFailedReadAreNotNew() {
        #expect(GrowthCenterPage.newlyEarned(growth(["a", "b"]), since: growth([], experience: nil)).isEmpty)
        // A record that was read and is empty is a real start.
        #expect(GrowthCenterPage.newlyEarned(growth(["a", "b"]), since: growth([])) == ["n-a", "n-b"])
        #expect(GrowthCenterPage.newlyEarned(growth(["a", "b"]), since: growth(["b", "a"])).isEmpty)
    }

    @Test func oneBadgeIsNotCountedAsMany() {
        #expect(L16ShareNow.lit(1).en == "1 badge earned")
        #expect(L16ShareNow.lit(0).en == "0 badges earned")
        #expect(L16ShareNow.lit(12).zh == "已点亮 12 枚勋章")
    }

    /// The server's words are trimmed, and one Chinese character is enough to keep them off the English page.
    @Test func aMixedSentenceStaysOffTheEnglishPage() {
        let own = CheinCopy(zh: "没有提交", en: "Not submitted")
        #expect(L16LiveMap.message("Code 12：已关闭", fallback: own).en == "Not submitted")
        #expect(L16LiveMap.message("\n ", fallback: own) == own)
        #expect(L16LiveMap.message(" Too short ", fallback: own).zh == "Too short")
    }
}
