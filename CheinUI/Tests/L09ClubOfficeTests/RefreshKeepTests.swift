import Testing
@testable import L09ClubOffice

// Pull to refresh on the club office: a choice is kept by its id, a failed read keeps the page unless the server
// refused, and 客户 asks 放弃修改？ only for a changed draft.

struct RefreshKeepChoiceTests {
    @Test func memberKeptByIdOverANewOrder() {
        let before: [Int] = [5302, 5303, 5305, 5308]
        let chosen: Int? = L09RefreshKeep.id(at: 1, in: before)
        #expect(chosen == 5303)
        let after: [Int] = [5308, 5305, 5303, 5302]
        #expect(L09RefreshKeep.index(of: chosen, in: after) == 2)
    }

    @Test func memberEmptiedWhenTheIdIsGone() {
        let chosen: Int? = L09RefreshKeep.id(at: 1, in: [5302, 5303, 5305])
        #expect(L09RefreshKeep.index(of: chosen, in: [5302, 5305]) == -1)
    }

    @Test func transferKeptByIdAndEmptiedWhenGone() {
        let before: [Int] = [11, 12, 13]
        let chosen: Int? = L09RefreshKeep.id(at: 2, in: before)
        #expect(L09RefreshKeep.index(of: chosen, in: [13, 11]) == 0)
        #expect(L09RefreshKeep.index(of: chosen, in: [11, 12]) == -1)
    }

    @Test func nothingChosenStaysEmpty() {
        #expect(L09RefreshKeep.id(at: -1, in: [1, 2]) == nil)
        #expect(L09RefreshKeep.index(of: nil, in: [1, 2]) == -1)
    }

    @Test func themeKeptByIdOverANewOrder() {
        #expect(L09RefreshKeep.topicIndex(of: 5102, in: [5102, 5101], untouched: false) == 0)
        #expect(L09RefreshKeep.topicIndex(of: 5102, in: [5101, 5103, 5102], untouched: true) == 2)
    }

    @Test func themeGoneFallsToTheFirstOnlyWhileUntouched() {
        #expect(L09RefreshKeep.topicIndex(of: 5102, in: [5101, 5103], untouched: true) == 0)
        #expect(L09RefreshKeep.topicIndex(of: 5102, in: [5101, 5103], untouched: false) == nil)
        #expect(L09RefreshKeep.topicIndex(of: 5102, in: [], untouched: true) == nil)
        // The next read of the same touched form: still no theme, never the first one by itself.
        #expect(L09RefreshKeep.topicIndex(of: nil, in: [5101, 5103], untouched: false) == nil)
        #expect(L09RefreshKeep.topicIndex(of: nil, in: [5101, 5103], untouched: true) == 0)
    }
}

struct RefreshKeepLeadTests {
    @Test func chosenLeadGoneIsNoticed() {
        #expect(L09RefreshKeep.leadLeft(chosen: 5303, in: [nil, 5302]) == true)
    }

    @Test func leadStillThereOrOwnerDefaultIsNot() {
        #expect(L09RefreshKeep.leadLeft(chosen: 5303, in: [nil, 5303, 5302]) == false)
        #expect(L09RefreshKeep.leadLeft(chosen: nil, in: [nil]) == false)
    }
}

struct RefreshKeepFailureTests {
    @Test func connectionFailureKeepsWhatIsShown() {
        #expect(L09RefreshKeep.keepsPage(L09LoadMessage.offline, shown: true) == true)
        #expect(L09RefreshKeep.keepsPage("服务暂时不可用", shown: true) == true)
    }

    @Test func refusalChangesThePage() {
        #expect(L09RefreshKeep.keepsPage(L09LoadMessage.noPermission, shown: true) == false)
        #expect(L09RefreshKeep.keepsPage(L09LoadMessage.missingParam, shown: true) == false)
        #expect(L09RefreshKeep.keepsPage(L09CheckinMessage.missing, shown: true) == false)
    }

    @Test func firstReadFailureShowsTheErrorState() {
        #expect(L09RefreshKeep.keepsPage(L09LoadMessage.offline, shown: false) == false)
    }
}

struct LeaveQuestionTests {
    @Test func untouchedDraftLeavesWithoutAQuestion() {
        let changed: Bool = L09LeaveQuestion.changed(draftTags: ["回头客"], draftRemark: "喜欢夜场 ", tags: ["回头客"], remark: "喜欢夜场")
        #expect(changed == false)
        #expect(L09LeaveQuestion.asks(editing: true, changed: changed) == false)
    }

    @Test func changedDraftAsks() {
        let tagAdded: Bool = L09LeaveQuestion.changed(draftTags: ["回头客", "团建"], draftRemark: "", tags: ["回头客"], remark: "")
        let remarkEdited: Bool = L09LeaveQuestion.changed(draftTags: [], draftRemark: "带孩子参加", tags: [], remark: "")
        #expect(L09LeaveQuestion.asks(editing: true, changed: tagAdded) == true)
        #expect(L09LeaveQuestion.asks(editing: true, changed: remarkEdited) == true)
    }

    @Test func notEditingNeverAsks() {
        #expect(L09LeaveQuestion.asks(editing: false, changed: true) == false)
    }
}
