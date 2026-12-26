import CheinRoute
import Testing
@testable import L15Account

// user-profile, another player (`member-profile/<id>`): which profile a route shows, and how a read becomes a state.

@Test func selfOrNoPersonIsTheOwnProfile() {
    #expect(L15AMember.subject(params: ["self": "1"], viewerID: 7) == .own)
    #expect(L15AMember.subject(params: ["self": "1", "id": "81"], viewerID: 7) == .own)
    #expect(L15AMember.subject(params: [:], viewerID: 7) == .own)
    #expect(L15AMember.subject(params: ["tab": "1"], viewerID: nil) == .own)
}

@Test func aDigitsIdIsThatPlayer() {
    #expect(L15AMember.subject(params: ["id": "81"], viewerID: 7) == .member(81))
    #expect(L15AMember.subject(params: ["id": "81"], viewerID: nil) == .member(81))
    // The viewer's own id is the own profile, not a visitor's view of it.
    #expect(L15AMember.subject(params: ["id": "7"], viewerID: 7) == .own)
}

@Test func anythingElseNamesNobody() {
    for raw in ["u2", "", "0", "-5", "081", "+81", " 81", "81a", "99999999999999999999999"] {
        #expect(L15AMember.subject(params: ["id": raw], viewerID: 7) == .invalid, "id \(raw)")
    }
    // A sample caller that passes only a name or a label never opens the viewer's own profile.
    #expect(L15AMember.subject(params: ["name": "阿柚"], viewerID: 7) == .invalid)
    #expect(L15AMember.subject(params: ["memberID": "81"], viewerID: 7) == .invalid)
}

@Test func canonicalIDAcceptsDigitsOnly() {
    #expect(L15AMember.canonicalID("1") == 1)
    #expect(L15AMember.canonicalID("208816") == 208816)
    #expect(L15AMember.canonicalID("00") == nil)
    #expect(L15AMember.canonicalID("１２") == nil)
}

private func profile(following: Int? = nil, followers: Int? = nil, likes: Int? = nil) -> L15AMemberProfile {
    L15AMemberProfile(id: 81, name: nil, avatarURL: nil, intro: nil, badge: nil, city: nil,
                      following: following, followers: followers, likes: likes, published: nil,
                      interests: [], workPictureURLs: [], isFollowed: nil)
}

@Test func readsMapToThePageStates() {
    let loaded = L15AMemberLoad.loaded(profile())
    #expect(L15AMember.phase(loaded, blocked: false) == "normal")
    #expect(L15AMember.phase(loaded, blocked: true) == "blocked")
    #expect(L15AMember.phase(.notFound, blocked: false) == "not-found")
    #expect(L15AMember.phase(.signedOut, blocked: false) == "signed-out")
    #expect(L15AMember.phase(.failed, blocked: false) == "error")
    // Blocked only changes a loaded profile: a failed read stays a failure.
    #expect(L15AMember.phase(.failed, blocked: true) == "error")
    #expect(L15AMember.phase(.notFound, blocked: true) == "not-found")
}

@Test func statsLeaveOutWhatTheServerDidNotSend() {
    #expect(L15AMember.stats(profile()).isEmpty)
    #expect(L15AMember.stats(profile(followers: 0)) == [L15AMember.Stat(kind: .followers, value: 0)])
    #expect(L15AMember.stats(profile(following: 3, followers: 5, likes: 9)).map(\.kind) == [.following, .followers, .likes])
    #expect(L15AMember.stats(profile(following: 3, likes: 9)).map(\.value) == [3, 9])
}


@Test func onePhotoIsSingularInEnglish() {
    #expect(UserProfileScreen.photoCount(1).en == "1 photo")
    #expect(UserProfileScreen.photoCount(2).en == "2 photos")
    #expect(UserProfileScreen.photoCount(1).zh == "1 张")
}

@Test func aMemberLinkOpensTheTabItNames() {
    #expect(L15AMember.tab(params: ["id": "81", "tab": "about"]) == 2)
    #expect(L15AMember.tab(params: ["id": "81", "tab": "achievements"]) == 1)
    #expect(L15AMember.tab(params: ["id": "81", "tab": "posts"]) == 0)
    // `projects` is a tab of the own mini-program page only; an unknown word is the first tab, as there.
    #expect(L15AMember.tab(params: ["id": "81", "tab": "projects"]) == 0)
    #expect(L15AMember.tab(params: ["id": "81"]) == 0)
}
