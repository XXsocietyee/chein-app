import Testing
@testable import L10Teams

// Team page phase 1, brief §3.2 and §6: the buttons for every role in every team status.

@Suite struct TeamPageButtonsTests {
    @Test func everyRoleInEveryStatus() {
        let expected: [L10TeamStatus: [L10TeamRole: [L10TeamButton]]] = [
            .recruiting: [.leader: [.invite, .disband], .member: [.invite, .leave], .visitor: [.invite, .join]],
            .full: [.leader: [.disband], .member: [.leave], .visitor: []],
            .inProgress: [.leader: [], .member: [], .visitor: []],
            .ended: [.leader: [], .member: [], .visitor: []],
            .disbanded: [.leader: [], .member: [], .visitor: []]
        ]
        for (status, roles) in expected {
            for role in L10TeamRole.allCases {
                #expect(L10TeamButtons.of(status: status, role: role) == roles[role], "\(status) \(role)")
            }
        }
    }

    @Test func aLeaderNeverGetsAPlainLeaveButton() {
        for status in L10TeamStatus.allCases {
            #expect(!L10TeamButtons.of(status: status, role: .leader).contains(.leave), "\(status)")
        }
    }

    @Test func anUnknownStatusShowsNothing() {
        for role in L10TeamRole.allCases {
            #expect(L10TeamButtons.of(status: .unknown, role: role).isEmpty)
        }
    }
}
