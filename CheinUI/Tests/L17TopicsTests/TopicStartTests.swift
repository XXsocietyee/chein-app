import CheinDesign
import CheinRoute
import SwiftUI
import Testing
@testable import L17Topics

/// Starting a self-play route without a form (US): what the button and the line above it say.
@MainActor @Suite struct TopicStartTests {
    @Test func everyStartStateIsInTheCatalog() throws {
        let page = try #require(L17Topics.pages.first { $0.id == "topic-detail" })
        for state in L17StartSample.states { #expect(page.states.contains(state)) }
        for state in ["normal", "route", "signed-out", "applied", "sold-out", "ended"] {
            #expect(page.states.contains(state))
            #expect(L17StartSample(rawValue: state) == nil)
        }
    }

    @Test func withoutAnOfferThePageKeepsItsButton() {
        #expect(L17StartFace.of(.unchanged, running: false, failed: false) == nil)
        #expect(L17StartFace.of(.unchanged, running: true, failed: true) == nil)
    }

    @Test func theButtonNamesWhatItDoes() {
        #expect(L17StartFace.of(.start, running: false, failed: false)?.title == L17StartCopy.start)
        #expect(L17StartFace.of(.start, running: false, failed: true)?.title == L17StartCopy.retry)
        #expect(L17StartFace.of(.getPass, running: false, failed: false)?.title == L17StartCopy.getPass)
        let running = L17StartFace.of(.start, running: true, failed: false)
        #expect(running?.working == true)
        #expect(running?.title == L17StartCopy.starting)
    }

    /// While a game starts the button shows its spinner at full strength: the kit dims a disabled dock button, so the
    /// working face is kept from taps by hit testing, not by `.disabled`, and the start itself ignores a second call.
    @Test func theStartingSpinnerIsNotDimmed() throws {
        let here = URL(fileURLWithPath: #filePath)
        let sources = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/L17Topics")
        let text = try String(contentsOf: sources.appendingPathComponent("Topics.swift"), encoding: .utf8)
        let id = try #require(text.range(of: ".accessibilityIdentifier(\"topic.cta.primary\")"))
        let style = try #require(text.range(of: ".buttonStyle(CheinDockButtonStyle(.primary))", options: .backwards, range: text.startIndex..<id.lowerBound))
        let modifiers = String(text[style.upperBound..<id.lowerBound])
        #expect(modifiers.contains(".disabled(ctaOff)"))
        #expect(modifiers.contains(".allowsHitTesting(startFace?.working != true)"))
        #expect(!modifiers.contains("working == true"))
        #expect(!modifiers.contains(".opacity("))
        let route = try #require(text.range(of: "private func startRoute() {"))
        let body = text[route.upperBound...].prefix(160)
        #expect(body.contains("guard !startRunning, startSample != .running else { return }"))
    }

    @Test func textsShowNoPriceAndNoOtherPlace() {
        let texts = [L17StartCopy.start, L17StartCopy.starting, L17StartCopy.getPass, L17StartCopy.included, L17StartCopy.failed, L17StartCopy.retry]
        for text in texts {
            #expect(text.zh.isEmpty == false)
            #expect(text.en.isEmpty == false)
            for banned in ["¥", "$", "小程序", "微信", "官网"] {
                #expect(text.zh.contains(banned) == false)
                #expect(text.en.contains(banned) == false)
            }
        }
    }

    /// A provider that knows nothing of the start (an older one) changes nothing.
    @Test func theDefaultAnswerIsTheOldPage() async {
        let old = OldProvider()
        #expect(old.l17StartOffer(topicID: 1) == .unchanged)
        #expect(old.l17PassIncluded(topicID: 1) == false)
        #expect(old.l17PassHeld == false)
        let page = old.l17StartedPage(topicID: 1)
        #expect((page == nil) == true)
        let outcome = await old.l17Start(topicID: 1)
        #expect(outcome == .ignored)
    }
}

@MainActor private final class OldProvider: L17TopicsData {
    var l17SignedIn: Bool { true }
    func l17Earnings() async -> CheinLoad<L17LiveEarnings> { .empty }
    func l17Income(filter: L17LiveIncomeFilter, page: Int) async -> CheinLoad<L17LiveIncomePage> { .empty }
    func l17Analysis() async -> CheinLoad<L17LiveAnalysis> { .empty }
    func l17GuideDocs() async -> CheinLoad<[L17LiveDoc]> { .empty }
    func l17GuideGames() async -> CheinLoad<[L17LiveGame]> { .empty }
    func l17ShelfGames() async -> CheinLoad<[L17LiveGame]> { .empty }
    func l17ShelfThemes() async -> CheinLoad<[L17LiveTheme]> { .empty }
    func l17MyProjects(kind: String) async -> CheinLoad<[L17LiveProject]> { .empty }
    func l17ProjectAction(_ action: L17LiveProjectAction) async -> L17LiveWriteResult { .unavailable }
    func l17Topics() async -> CheinLoad<[L17LiveTopic]> { .empty }
    func l17Topic(id: Int) async -> CheinLoad<L17LiveTopic> { .empty }
    func l17Game(id: Int, own: Bool) async -> CheinLoad<L17LiveGame> { .empty }
    func l17Theme(id: Int) async -> CheinLoad<L17LiveThemeDetail> { .empty }
}
