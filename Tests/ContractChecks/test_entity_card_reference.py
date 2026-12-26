"""Reference-style source guards; rendered layout and accessibility still require Apple tests."""
import pathlib
import unittest
ROOT=pathlib.Path(__file__).resolve().parents[2]
class EntityCardReferenceTests(unittest.TestCase):
    def test_full_bleed_gradient_has_no_outline_or_reference_asset(self):
        source=(ROOT/'App/QuestifyImageEntityCard.swift').read_text()
        for text in ['scaledToFill()','LinearGradient','scrimOpacity','foregroundStyle(.white)','QuestifyCardArtwork.safeURL','QuestifyReduceMotion','colorSchemeContrast']:
            self.assertIn(text,source)
        for text in ['.stroke(','.strokeBorder(','.border(','622cb761b29c81918560af7d58371413','9AE7A155-77DD-44D3-8A49-D47E44997A34']:
            self.assertNotIn(text,source)
        self.assertIn('0.94 : 0.86',source)
        self.assertIn('Text(verbatim:subtitle).font(.subheadline).lineLimit(nil)',source)
        self.assertNotIn('.lineLimit(3)',source)
        self.assertIn('details().font(.subheadline).lineLimit(nil).fixedSize(horizontal:false,vertical:true)',source)
        text_panel = source.split('VStack(alignment:.leading,spacing:10) {', 1)[1].split('\n        }\n        .frame(', 1)[0]
        self.assertIn('.background(.black)', text_panel)
        self.assertIn('.environment(\\.colorScheme,.dark)', text_panel)
        self.assertEqual(source.count('.environment(\\.colorScheme,.dark)'), 1)
        self.assertNotIn('.environment(\\.colorScheme', source.split('        .background {', 1)[1])
    def test_club_and_topic_use_shared_entity_component(self):
        # ClubRow is now the mini-program club card (P/021) with its own cover/logo layout; topics and home keep the shared card.
        self.assertIn('QuestifyImageEntityCard(', (ROOT/'App/TopicBrowserView.swift').read_text())
        # Home replaced the entity card on purpose with one unified stream card (69ed82a7c): every stream
        # item (topic, activity, shop) is drawn by the one HomeFeedCard, whose cover keeps the shared
        # QuestifyCardArtwork URL guard and the shared fallback cover.
        home=(ROOT/'App/HomeFeedView.swift').read_text()
        self.assertEqual(home.count('HomeFeedCard(item: item,'), 1)
        card=home.split('struct HomeFeedCard: View {',1)[1]
        artwork=card.split('@ViewBuilder private var streamCoverArtwork: some View {',1)[1].split('private var streamCoverPlaceholder',1)[0]
        self.assertIn('if let url = QuestifyCardArtwork.safeURL(safeImageSource) {', artwork)
        self.assertIn('failure: { streamCoverPlaceholder }', artwork)
        self.assertIn('MPAsset.BannerCover.homeRouteCityPlaceholder', card.split('private var streamCoverPlaceholder',1)[1].split('}',1)[0])
        club=(ROOT/'App/ClubComponents.swift').read_text()
        self.assertIn('QuestifyCardArtwork.safeURL(club.cover)',club)
        self.assertIn('club.memberCount',club)
        self.assertNotIn('Image("',club)
