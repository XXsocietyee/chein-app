"""ui-3 all-in 7, area waysin (12-26): role card rows, the my-projects map choice, the club-source theme link."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def test_role_card_rows_open_character_with_the_theme_id():
    data = read("CheinUI/Sources/L12Passes/L12PassesData.swift")
    assert "func characterCardTopic(recordID: String) async -> String?" in data
    listing = read("CheinUI/Sources/L12Passes/ParticipationListScreen.swift")
    detail = read("CheinUI/Sources/L12Passes/ParticipationDetailScreen.swift")
    for text in (listing, detail):
        assert 'params: ["param": topic]' in text or '["param": topic]' in text
    # The probe is per record (sheet or detail), never a loop over the list.
    assert "characterCardTopic(recordID: asked)" in listing
    assert "characterCardTopic(recordID: asked)" in detail
    assert not re.search(r"ForEach[^\n]*\n[^\n]*characterCardTopic", listing)
    assert "Live has no character read for a record" not in listing


def test_role_card_live_read_is_own_record_then_probe():
    live = read("App/CheinDataL12PassesLive.swift")
    body = live.split("func characterCardTopic(recordID: String)")[1].split("static func characterTopic")[0]
    assert "reader.detail(id: number)" in body
    assert "session.probeCharacterCard(topicID: topicID)" in body
    assert "session.account?.id == viewer" in body


def test_my_projects_map_opens_the_map_app_choice():
    projects = read("CheinUI/Sources/L17Topics/Projects.swift")
    card = projects.split("struct L17ProjectCard: View")[1].split("// MARK: - template card")[0]
    assert '"roam-map"' not in card
    assert "CheinMapApp.installed()" in card
    assert "cheinActions(" in card
    assert "复制地址" in card


def test_club_ticket_link_opens_native_topic_with_source():
    entry = read("App/MPParityDeepLinkEntry.swift")
    assert "if path == TopicClubShareLink.page, let request = clubTicketTopic(query) { return request }" in entry
    page = entry.split("static func page(path: String, query: [String: String], content: Bool)")[1]
    # Before the content rule, so a tap keeps the source too.
    assert page.index("clubTicketTopic(query)") < page.index("if content, let kind")
    assert 'isSubset(of: ["id", "sourceClubId", "clubCode"])' in entry
    assert "final class TopicTicketSourceHandoff" in entry
    live = read("App/CheinDataL17TopicsLive.swift")
    assert "SessionTopicSelfPlayView(session: session, topic: detail, ticketSource: source)" in live
    assert "TopicTicketSourceHandoff.shared.source(topicID: topicID, accountID: session.account?.id)" in live
