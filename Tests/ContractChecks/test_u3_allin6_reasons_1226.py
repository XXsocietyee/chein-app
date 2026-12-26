"""ui-3 all-in 6, area reasons (12-26): contracts for the repairs of this branch.

Each test reads the source it pins; the Swift type check runs on ui-3's Mac.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def between(source: str, start: str, end: str) -> str:
    i = source.index(start)
    return source[i: source.index(end, i + len(start))]


class RefusedPostReason(unittest.TestCase):
    """(1) QA-541: a refused post or edit keeps the server's sentence and is no longer pending."""

    def test_service_keeps_the_refusal_sentence(self):
        service = read("Core/SquareWorkspaceService.swift")
        send = between(service, "private func send(", "private func objectData(")
        self.assertIn("refusalNote.message = nil", send)
        self.assertIn('root["msg"] as? String', send)
        self.assertIn("throw SquareWorkspaceFailure.rejected(code)", send)
        self.assertIn("public var lastRefusalMessage: String?", service)
        # The shared case stays as it is (RoamSquareShare and the old screens match it).
        self.assertIn("rejected(Int)", read("Core/SquareWorkspaceContracts.swift"))

    def test_confirm_frees_only_a_refused_write(self):
        coordinator = read("Core/SquareWorkspaceCoordinator.swift")
        confirm = between(coordinator, "public func confirm(", "public func saveServer(")
        self.assertIn("lastRefusal = nil", confirm)
        self.assertIn("var accepted = false", confirm)
        # accepted is set right after the write answered, before any read-back.
        legacy = between(confirm, "try await api.legacyPublish(", "if let id = value.draft.postID")
        self.assertIn("accepted = true", legacy)
        v1 = between(confirm, "let submitted = ", "let fresh = try await freshDetail")
        self.assertIn("accepted = true", v1)
        catch = confirm[confirm.index("} catch {"):]
        self.assertIn("if !accepted, case .rejected? = error as? SquareWorkspaceFailure", catch)
        self.assertIn("pending: false, receipt: nil", catch)
        self.assertIn("lastRefusal = api.lastRefusalMessage", catch)
        self.assertIn('status = "squareWorkspace.unknown"; throw error', catch)

    def test_adapter_passes_the_sentence_and_names_the_network_only_for_it(self):
        live = read("App/CheinDataL06MessagesLive.swift")
        confirm = between(live, "func confirmPost(acceptGuideline: Bool)", "private func renewEditDraft(")
        self.assertIn("coordinator.lastRefusal", confirm)
        self.assertIn("L06PostComposeFailure.refused(sentence).message", confirm)
        self.assertIn("case .invalid, .missingMediaProof, .malformed:", confirm)
        self.assertEqual(confirm.count('return .failed(message: "")'), 1)
        self.assertIn('error is URLError ? "" : L06PostComposeFailure.other.message', live)

    def test_editor_draws_the_refusal_line(self):
        editor = read("CheinUI/Sources/L06Messages/U3PostEditor.swift")
        self.assertIn("public enum L06PostComposeFailure", editor)
        self.assertIn("CheinSafety.serverSentence(server)", editor)
        self.assertIn('"发布未通过，请修改后再试"', editor)
        self.assertIn('"发布失败，请稍后再试"', editor)
        # The network line stays for the network only.
        self.assertIn('"发布失败，请检查网络"', editor)
        sheet = read("CheinUI/Sources/L06Messages/PostComposeSheet.swift")
        self.assertEqual(sheet.count("failKind = L06PostComposeFailure(message: message)"), 2)
        self.assertIn("U3PostFailedLine(reason: failReason, failure: failKind)", sheet)


class OldSquareCommentDelete(unittest.TestCase):
    """(2) GATE B2: `POST api/comment/delete` (multipart `id`, signed in) is admitted exactly, and 删除 is offered."""

    def test_exact_admission(self):
        routes = read("App/ReviewedProductionRoutes.swift")
        form = between(routes, "enum ReviewedProductionFormMutationRoute {", "/// Handover 23 non-money paths.")
        case = between(form, 'case baseURL.appendingPathComponent("api/comment/delete").absoluteString:', "case baseURL.appendingPathComponent(\"api/coupon/qr-token\")")
        self.assertIn('requiredKeys = ["id"]; positiveKey = "id"; requiredTypeField = nil', case)
        # The canonical rebuild keeps the body exact: one positive id, nothing else.
        self.assertIn("return canonical.httpBody == body", form)
        # The branch that runs it asks for a signed-in viewer in the China Release.
        root = read("App/AppCompositionRoot.swift")
        branch = between(root, "} else if ReviewedProductionFormMutationRoute.accepts(request, baseURL: api.baseURL, token: captured.token) {", "} else if")
        self.assertIn("captured.isSignedInContentViewer", branch)
        self.assertIn("deployment.productionGatesEnabled", branch)

    def test_delete_is_offered_and_read_back(self):
        live = read("App/CheinDataL06MessagesLive.swift")
        offer = between(live, "private static func offersDelete(", "private static func failure(")
        self.assertIn('if comment.generation == .legacySquare { return comment.lifecycle != "DELETED" }', offer)
        views = read("CheinUI/Sources/L06Messages/PostViews.swift")
        delete = between(views, "private func deleteLiveComment(_ commentID: Int) {", "/// One answer:")
        self.assertLess(delete.index("if legacy {"), delete.index("let text = CheinSafety.failureText(result)"))
        self.assertIn("await loadLive(postID, keepShown: true)", delete)


class PostHeartWithoutAnswer(unittest.TestCase):
    """(3) The post's own heart without an answer reads the post again."""

    def test_unconfirmed_like_rereads(self):
        views = read("CheinUI/Sources/L06Messages/PostViews.swift")
        like = between(views, "private func likeLive(_ id: Int) {", "private func commentLive(")
        self.assertIn("if result == .unconfirmed { await loadLive(id, keepShown: true) }", like)
        # The heart still changes only after `.done`.
        self.assertLess(like.index("guard result == .done else {"), like.index("liked = next"))


class SearchNextPages(unittest.TestCase):
    """(4) search-results: next pages of 主题 and 活动, read beside the hash-pinned Core reader."""

    def test_reader_reads_page_n_with_the_body_of_page_1(self):
        reader = read("App/GlobalSearchLinksAndTemplates.swift")
        self.assertIn("func searchWithPages(_ query: GlobalSearchQuery) async throws -> (results: GlobalSearchResults, fullKinds: Set<GlobalSearchKind>)", reader)
        self.assertIn("try await searchWithPages(query).results", reader)
        page = between(reader, "func searchPage(_ query: GlobalSearchQuery, kind: GlobalSearchKind, page: Int)", "private static func topicResults(")
        self.assertIn("guard page >= 2, kind == .topic || kind == .activity else { throw APIError.invalidRequest }", page)
        self.assertIn("return (rows, count >= globalPageSize)", page)
        self.assertIn("pageNum: page, pageSize: globalPageSize", reader)
        self.assertNotIn("pageNum: 1, pageSize: globalPageSize", reader)
        self.assertIn("topics.rows.count >= globalPageSize", reader)

    def test_core_reader_is_untouched(self):
        # test_global_search_category_recovery.py pins Core/SearchMapReading.swift; the new read lives in the App reader.
        self.assertNotIn("searchPage", read("Core/SearchMapReading.swift"))

    def test_adapter_and_page(self):
        data = read("CheinUI/Sources/L02Discover/L02DiscoverData.swift")
        self.assertIn("func l02SearchMore(_ query: L02LiveSearchQuery, kind: String, page: Int) async -> CheinLoad<L02LiveResults>", data)
        self.assertIn("public var moreKinds: Set<String>", data)
        live = read("App/CheinDataL02DiscoverLive.swift")
        more = between(live, "func l02SearchMore(", "private static func result(")
        self.assertIn("pages.searchPage(core, kind: lane, page: page)", more)
        page = read("CheinUI/Sources/L02Discover/Search.swift")
        load = between(page, "private func loadMore() {", "/// all-in 6 reasons: one next page of a lane.")
        self.assertIn("data.l02SearchMore(request, kind: lane, page: next)", load)
        self.assertIn("guard !loadingMore else { return }", load)
        self.assertNotIn("loadedMore = true\n                moreFailed = false\n            }\n            return", load)
        append = between(page, "private func appendPage(", "/// `data-push`")
        self.assertIn("!known.contains($0.id)", append)
        self.assertIn("liveMoreFailed.insert(lane)", append)
        # The drawn controls: 加载更多, 这一页加载失败 · 重试本页, 没有更多了.
        self.assertIn('CheinCopy(zh: "重试本页", en: "Retry this page")', page)
        self.assertIn("if pageFailed {", page)
        self.assertIn("} else if noMore {", page)


class CityPickerLocate(unittest.TestCase):
    """(5) city-picker: 当前定位 and 重新定位 with the home-city consent; without it home's consent card first."""

    def test_page(self):
        page = read("CheinUI/Sources/L02Discover/MapCity.swift")
        picker = page[page.index("struct L02CityPicker: View {"):]
        self.assertIn("if sessionPage == nil || homeConsent == .given {", picker)
        consent = between(picker, "private func readHomeConsent() async {", "private func agreeHomeCity() {")
        self.assertIn("case .given: relocate()", consent)
        self.assertIn("case .ask: withAnimation(CheinMotion.push) { consentCard = true }", consent)
        agree = between(picker, "private func agreeHomeCity() {", "/// 重新定位:")
        self.assertIn("guard !agreeing", agree)
        self.assertLess(agree.index("guard saved else {"), agree.index("homeConsent = .given"))
        relocate = between(picker, "private func relocate() {", "private var content: some View {")
        self.assertIn("data.l02LocateHomeCity()", relocate)
        self.assertIn("guard ticket == locateTicket else { return }", relocate)
        self.assertIn('case .denied: mode = "no-permission"', relocate)
        # The preview's timer no longer stands in for a live locate.
        self.assertIn('guard live == "locating", !locatesLive else { return }', picker)
        self.assertIn("L02HomeCityConsentCard(busy: agreeing", picker)

    def test_home_and_picker_share_one_card(self):
        home = read("CheinUI/Sources/L02Discover/HomeFeed.swift")
        self.assertIn("struct L02HomeCityConsentCard: View {", home)
        self.assertIn("L02HomeCityConsentCard(busy: locating", home)
        self.assertEqual(home.count('"首页城市定位"'), 1)

    def test_adapter_reads_like_home(self):
        live = read("App/CheinDataL02DiscoverLive.swift")
        consent = between(live, "func l02HomeCityConsent() async -> L02HomeCityConsent {", "func l02AgreeHomeCity()")
        self.assertIn("coordinator.latestHomeCityLocationConsent()", consent)
        self.assertIn("HomeCityLocationConsentRecord.isRevoked(baseline)", consent)
        self.assertIn("HomeCityLocationConsentRecord.shouldAsk(baseline) ? .ask : .given", consent)
        agree = between(live, "func l02AgreeHomeCity() async -> Bool {", "func l02DeclineHomeCity()")
        self.assertIn("coordinator.recordHomeCityLocationAgree()", agree)
        locate = between(live, "func l02LocateHomeCity() async -> L02HomeCityFix {", "private static func area(")
        self.assertIn("HomeCityCentre.nearest(to: fix.coordinate)", locate)


class ShopCategoryStaysOffTheActivityList(unittest.TestCase):
    """(6) 7b of #1427: the shop 品类 goes only to `api/city/nodes` as `categoryId`."""

    def test_shop_layer_alone(self):
        reader = read("App/GlobalSearchLinksAndTemplates.swift")
        nodes = between(reader, "func shopNodes(_ query: CityNodeSearchQuery)", "func cityActivityPage(")
        self.assertIn("service.cityNodes(query, token: credential)", nodes)
        self.assertNotIn("citySearch", nodes.split("{", 1)[1])
        self.assertNotIn("cityActivityPage", nodes)
        live = read("App/CheinDataL02DiscoverLive.swift")
        case = between(live, "case .id(let id):", "case .missing:")
        self.assertIn("pages.shopNodes(shopQuery)", case)
        self.assertLess(case.index("Self.withActivities(of: city, nodes: nil, reader: reader)"), case.index("pages.shopNodes(shopQuery)"))
        live_branch = between(case, "if let pages = reader as? PlayerContentSearchMapReader {", "} else {")
        self.assertNotIn("citySearch", live_branch)


class NoSampleFaceOnLivePages(unittest.TestCase):
    """(7) QA-550 outside L06: the sample face `avatar.jpg` only where samples are allowed (L02; L17 draws none live)."""

    def test_square_face(self):
        square = read("CheinUI/Sources/L02Discover/Square.swift")
        face = between(square, "private struct L02SQAvatar: View {", "private struct L02SQGlassButton")
        self.assertLess(face.index("if CheinData.samplesAllowed {"), face.index("CheinPicture(L02Pic.avatar)"))
        self.assertIn("L02SNFace(name: name, url: nil, size: size)", face)

    def test_other_l02_and_l17_hits_stay_sample_only(self):
        saved = read("CheinUI/Sources/L02Discover/SavedNotify.swift")
        card = between(saved, "private func postCard(_ post: L02PostCard) -> some View {", "Text(post.who.text(lang))")
        self.assertLess(card.index("if isLive {"), card.index("CheinPicture(L02Pic.avatar)"))
        topics = read("CheinUI/Sources/L17Topics/Topics.swift")
        self.assertIn('L17Mark(symbol: "person.fill", picture: liveMode ? nil : L17Pic.avatar)', topics)
        self.assertIn("if let clubMode, L17Data.showsSamples {", topics)
        projects = read("CheinUI/Sources/L17Topics/Projects.swift")
        self.assertIn('(liveMode || session.pageState == "empty" || status != "进行中") ? [] : L17Data.regs', projects)


if __name__ == "__main__":
    unittest.main()
