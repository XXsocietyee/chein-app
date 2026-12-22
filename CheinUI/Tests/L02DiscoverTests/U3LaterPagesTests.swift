import Testing
@testable import L02Discover

// U3 (12-22): city-picker search never leaves an empty letter group, and a miss has no groups at all.

@Test func citySearchMissHasNoGroups() {
    #expect(L02CityPicker.groups("不存在的城市", in: L02City.all).isEmpty)
}

@Test func citySearchGroupsAreNeverEmpty() {
    for query in ["", "上", "S", "shen", "州"] {
        let groups = L02CityPicker.groups(query, in: L02City.all)
        #expect(groups.allSatisfy { !$0.1.isEmpty })
        #expect(groups.allSatisfy { group in group.1.allSatisfy { $0.letter == group.0 } })
    }
}
