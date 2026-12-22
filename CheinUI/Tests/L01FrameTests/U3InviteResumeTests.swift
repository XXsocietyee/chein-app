import Foundation
import Testing
@testable import L01Frame

// u3b · invite-resume: the link reader, the page model and the shown-once gate.
// `links.example` stands in for the configured host; no real domain is used.

private let hosts: Set<String> = ["https://links.example"]

// MARK: link reader

@Test func readsOurTeamLink() {
    #expect(U3InviteResumeLink.read("https://links.example/j/7k3qmp", hosts: hosts) == U3InviteResumeLink(kind: .team, value: "7K3QMP"))
    #expect(U3InviteResumeLink.read("https://LINKS.example/j/7K3QMP?from=singlemessage", hosts: hosts)?.value == "7K3QMP")
}

@Test func readsEventAndThemeLinks() {
    #expect(U3InviteResumeLink.read("https://links.example/e/AbC_9-x", hosts: hosts) == U3InviteResumeLink(kind: .event, value: "AbC_9-x"))
    #expect(U3InviteResumeLink.read("https://links.example/t/12", hosts: hosts) == U3InviteResumeLink(kind: .theme, value: "12"))
}

@Test func readsOurLinkInsideALongerText() {
    let glued = "阿柚邀请你加入「周末小队」https://links.example/j/7K3QMP点开就能一起玩"
    #expect(U3InviteResumeLink.read(glued, hosts: hosts) == U3InviteResumeLink(kind: .team, value: "7K3QMP"))
    let spaced = "来一起走吧 https://links.example/t/42。"
    #expect(U3InviteResumeLink.read(spaced, hosts: hosts) == U3InviteResumeLink(kind: .theme, value: "42"))
    let noScheme = "复制这条：links.example/e/T0K3N 打开城瘾"
    #expect(U3InviteResumeLink.read(noScheme, hosts: hosts) == U3InviteResumeLink(kind: .event, value: "T0K3N"))
    let foreignFirst = "https://elsewhere.example/x then https://links.example/j/ABCDEF"
    #expect(U3InviteResumeLink.read(foreignFirst, hosts: hosts) == U3InviteResumeLink(kind: .team, value: "ABCDEF"))
}

@Test func readsABareTeamCode() {
    #expect(U3InviteResumeLink.read(" 7k3 qmp\n", hosts: hosts) == U3InviteResumeLink(kind: .team, value: "7K3QMP"))
    #expect(U3InviteResumeLink.read(String(repeating: "a", count: 32), hosts: hosts)?.kind == .team)
    // Works without any configured host: a bare code needs none.
    #expect(U3InviteResumeLink.read("ABCDEF", hosts: []) == U3InviteResumeLink(kind: .team, value: "ABCDEF"))
}

@Test func rejectsForeignLinks() {
    #expect(U3InviteResumeLink.read("https://elsewhere.example/j/7K3QMP", hosts: hosts) == nil)
    #expect(U3InviteResumeLink.read("http://links.example/j/7K3QMP", hosts: hosts) == nil)
    #expect(U3InviteResumeLink.read("https://links.example.elsewhere.example/j/7K3QMP", hosts: hosts) == nil)
    #expect(U3InviteResumeLink.read("https://xlinks.example/j/7K3QMP", hosts: hosts) == nil)
    #expect(U3InviteResumeLink.read("https://me@links.example/j/7K3QMP", hosts: hosts) == nil)
    #expect(U3InviteResumeLink.read("https://links.example:8443/j/7K3QMP", hosts: hosts) == nil)
    // A foreign link next to six letters is not read as a bare code.
    #expect(U3InviteResumeLink.read("https://elsewhere.example/ABCDEF", hosts: hosts) == nil)
    #expect(U3InviteResumeLink.read("今天天气不错", hosts: hosts) == nil)
    #expect(U3InviteResumeLink.read("", hosts: hosts) == nil)
}

@Test func rejectsWrongShapesOnOurHost() {
    #expect(U3InviteResumeLink.read("https://links.example/j/7K3QM0", hosts: hosts) == nil) // 0 is not in the code alphabet
    #expect(U3InviteResumeLink.read("https://links.example/t/007", hosts: hosts) == nil)
    #expect(U3InviteResumeLink.read("https://links.example/t/0", hosts: hosts) == nil)
    #expect(U3InviteResumeLink.read("https://links.example/x/12", hosts: hosts) == nil)
    #expect(U3InviteResumeLink.read("https://links.example/j/7K3QMP/more", hosts: hosts) == nil)
    #expect(U3InviteResumeLink.read("https://links.example/e/" + String(repeating: "a", count: 65), hosts: hosts) == nil)
}

@Test func normalisesConfiguredHosts() {
    #expect(U3InviteResumeLink.normalizedHosts(["https://Links.Example/", " links.example ", "", "nodot", "bad host.example"]) == ["links.example"])
}

// MARK: page model

private final class Calls: @unchecked Sendable {
    var lookUps = 0
}

private func invite(_ kind: U3InviteResumeLink.Kind = .team) -> U3InviteResumeInvite {
    U3InviteResumeInvite(link: U3InviteResumeLink(kind: kind, value: "7K3QMP"), inviter: "阿柚", title: "老建筑年份线索", when: "周六 14:00",
                         detail: .team(name: "周末小队", joined: 3), cover: nil)
}

private func service(_ answer: U3InviteResumeAnswer, calls: Calls = Calls(),
                     accept: U3InviteResumeAcceptResult = .open(page: "team-detail", params: ["id": "1"])) -> U3InviteResumeService {
    U3InviteResumeService(
        hosts: hosts,
        lookUp: { _ in calls.lookUps += 1; return answer },
        accept: { _ in accept },
        keep: { _ in true }
    )
}

@MainActor @Test func foundInvitationTurnsTheCard() async {
    let model = U3InviteResumeModel(service: service(.found(invite())))
    await model.paste(["阿柚邀请你 https://links.example/j/7K3QMP"])
    #expect(model.phase == .found(invite()))
    #expect(model.finds == 1)
    #expect(model.misses == 0)
}

@MainActor @Test func foreignPasteIsNotOursAndNeverAsksTheServer() async {
    let calls = Calls()
    let model = U3InviteResumeModel(service: service(.found(invite()), calls: calls))
    await model.paste(["https://elsewhere.example/j/7K3QMP"])
    #expect(model.phase == .notOurs)
    #expect(model.misses == 1)
    #expect(calls.lookUps == 0)
}

@MainActor @Test func expiredAndFullComeFromTheServer() async {
    let expired = U3InviteResumeModel(service: service(.expired(inviter: "阿柚")))
    await expired.paste(["7K3QMP"])
    #expect(expired.phase == .expired(inviter: "阿柚"))
    #expect(expired.expiredInviter == "阿柚")

    let full = U3InviteResumeModel(service: service(.full(invite())))
    await full.paste(["7K3QMP"])
    #expect(full.phase == .full(invite()))

    let unknown = U3InviteResumeModel(service: service(.unknown))
    await unknown.paste(["7K3QMP"])
    #expect(unknown.phase == .notOurs)
}

@MainActor @Test func networkErrorKeepsThePastedTextForRetry() async {
    let calls = Calls()
    let model = U3InviteResumeModel(service: service(.failed, calls: calls))
    let text = "阿柚邀请你 https://links.example/j/7K3QMP"
    await model.paste([text])
    #expect(model.phase == .error)
    #expect(model.pasted == text)
    await model.retry()
    #expect(calls.lookUps == 2)
    #expect(model.pasted == text)
}

@MainActor @Test func acceptOpensTheHostsPageOrStaysOnFailure() async {
    let model = U3InviteResumeModel(service: service(.found(invite())), phase: .found(invite()))
    let target = await model.accept()
    #expect(target?.page == "team-detail")

    let failing = U3InviteResumeModel(service: service(.found(invite()), accept: .failed), phase: .found(invite()))
    #expect(await failing.accept() == nil)
    #expect(failing.phase == .found(invite()))

    let full = U3InviteResumeModel(service: service(.found(invite()), accept: .full(invite())), phase: .found(invite()))
    #expect(await full.accept() == nil)
    #expect(full.phase == .full(invite()))
}

@MainActor @Test func withoutAServiceNothingIsInvented() async {
    let model = U3InviteResumeModel()
    await model.paste(["7K3QMP"])
    #expect(model.phase == .error)
    #expect(model.phase.invite == nil)
}

// MARK: shown once per install

private final class MemoryStore: U3InviteResumeStore {
    var values: [String: Bool] = [:]
    func bool(forKey defaultName: String) -> Bool { values[defaultName] ?? false }
    func set(_ value: Bool, forKey defaultName: String) { values[defaultName] = value }
}

@Test func showsOncePerInstall() {
    let store = MemoryStore()
    let once = U3InviteResumeOnce(store: store)
    #expect(once.shouldShow(openedByLink: false, available: true))
    once.markShown()
    #expect(!once.shouldShow(openedByLink: false, available: true))
    // A new install starts with an empty store.
    #expect(U3InviteResumeOnce(store: MemoryStore()).shouldShow(openedByLink: false, available: true))
}

@Test func linkOpenedAppUsesItUpAndUnwiredHostNeverShows() {
    let linked = MemoryStore()
    #expect(!U3InviteResumeOnce(store: linked).shouldShow(openedByLink: true, available: true))
    #expect(U3InviteResumeOnce(store: linked).wasShown)

    let unwired = MemoryStore()
    #expect(!U3InviteResumeOnce(store: unwired).shouldShow(openedByLink: false, available: false))
    #expect(!U3InviteResumeOnce(store: unwired).wasShown)
}
