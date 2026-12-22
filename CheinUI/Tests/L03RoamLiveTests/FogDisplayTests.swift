import Foundation
import Testing
@testable import L03RoamLive

// ui-1 fog-memory: the 地图显示 switches are stored on this phone and default to on.

@Test func fogDisplaySwitchesDefaultOn() throws {
    let defaults = try #require(UserDefaults(suiteName: "l03.fogDisplay.test.default"))
    defaults.removePersistentDomain(forName: "l03.fogDisplay.test.default")
    #expect(L03FogDisplay.fogOn(defaults))
    #expect(L03FogDisplay.earlierOn(defaults))
}

@Test func fogDisplaySwitchesReadStoredValues() throws {
    let name = "l03.fogDisplay.test.stored"
    let defaults = try #require(UserDefaults(suiteName: name))
    defaults.removePersistentDomain(forName: name)
    defaults.set(false, forKey: L03FogDisplay.fogKey)
    defaults.set(false, forKey: L03FogDisplay.earlierKey)
    #expect(!L03FogDisplay.fogOn(defaults))
    #expect(!L03FogDisplay.earlierOn(defaults))
    defaults.set(true, forKey: L03FogDisplay.earlierKey)
    #expect(L03FogDisplay.earlierOn(defaults))
    defaults.removePersistentDomain(forName: name)
}

@Test func fogDisplayKeysAreDistinctAndPrefixed() {
    #expect(L03FogDisplay.fogKey != L03FogDisplay.earlierKey)
    #expect(L03FogDisplay.fogKey.hasPrefix("l03."))
    #expect(L03FogDisplay.earlierKey.hasPrefix("l03."))
}
