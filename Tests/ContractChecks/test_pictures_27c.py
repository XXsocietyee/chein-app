"""Batch 27 small repairs, round 2 (PICTURES-27C). Source checks: Swift cannot be built here."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / 'CheinUI' / 'Sources'


def read(path):
    return (ROOT / path).read_text()


class FailedPullWording(unittest.TestCase):
    """Point 7: a failed pull says 刷新失败，请重试 / Couldn't refresh. Try again in our lanes."""

    LANES = ['L01Frame', 'L03RoamLive', 'L04Passport', 'L05Journey', 'L15Account', 'L16Growth', 'L20Play']
    OLD = ['没能刷新', '刷新失败，请稍后重试', '刷新失败，仍显示上次的结果', 'Showing the last result']

    def test_no_old_form_in_our_lanes(self):
        for lane in self.LANES:
            for path in (SOURCES / lane).rglob('*.swift'):
                text = path.read_text()
                for old in self.OLD:
                    self.assertNotIn(old, text, f'{path.relative_to(ROOT)}: {old}')

    def test_user_profile_refresh_line(self):
        text = read('CheinUI/Sources/L15Account/UserProfileScreen.swift')
        self.assertIn('C("刷新失败，请重试", "Couldn\'t refresh. Try again")', text)


class PrivacySheetHasNoAISentence(unittest.TestCase):
    """Point 2: 1.0 has no AI; the 隐私与定位 sheet keeps only the location sentence of the consent gate."""

    ZH = '位置用于首页城市、附近内容、到点打卡、现场玩法和漫游记录；只有你开启共享，其他玩家才能看到'
    EN = ('Location is used for your home city, nearby results, check-ins, on-site play and roam records. '
          'Other players see it only if you turn on sharing.')

    def test_sheet_and_catalogue_copy(self):
        for path in ['CheinUI/Sources/L15Account/SettingsScreen.swift', 'Resources/MemberProfile.xcstrings']:
            text = read(path)
            for gone in ['第三方模型', 'third-party models', self.ZH + '。']:
                self.assertNotIn(gone, text, (path, gone))
        sheet = read('CheinUI/Sources/L15Account/SettingsScreen.swift')
        self.assertIn(f'C("{self.ZH}", "{self.EN}")', sheet)
        self.assertIn('查看《用户隐私保护指引》', sheet)
        self.assertIn(self.ZH, read('App/UsageConsentGateView.swift'))


class SealsUseTheKitSerif(unittest.TestCase):
    """Point 3: home and me seals and the onboarding stamp glyphs use the kit's bundled black serif."""

    def test_l01_a1_seal_is_the_kit_seal(self):
        text = read('CheinUI/Sources/L01Frame/L01MeA1.swift')
        body = text[text.index('struct L01A1Seal: View {'):text.index('enum L01MeA1 {')]
        self.assertIn('CheinSeal(glyph, size: size, rotation: rotation, off: off, grid: grid)', body)
        self.assertIn('.dynamicTypeSize(...DynamicTypeSize.large)', body)
        self.assertNotIn('NotoSerifSC-Bold', body)
        self.assertNotIn('.custom(', body)

    def test_kit_seal_keeps_the_tile(self):
        kit = read('CheinUI/Sources/CheinDesign/CheinSealKit.swift')
        seal = kit[kit.index('public struct CheinSeal: View {'):kit.index('public struct CheinPerforatedPaper')]
        for part in ['let corner = size * 0.12', 'dash: off ? [3, 2] : []', '.padding(size * 0.08)',
                     '.font(.cheinSeal(size: size * 0.56))', '.minimumScaleFactor(0.5)', '.frame(width: size, height: size)',
                     '.shadow(color: off ? .clear : Color.black.opacity(0.08), radius: 0, y: 1)', '.rotationEffect(.degrees(rotation))']:
            self.assertIn(part, seal)

    def test_onboarding_has_no_system_serif(self):
        text = read('CheinUI/Sources/L01Frame/Onboarding.swift')
        self.assertNotIn('.fontDesign(.serif)', text)
        self.assertGreaterEqual(text.count('.font(.cheinSeal(size:'), 4)


class OneLocationPin(unittest.TestCase):
    """Point 4: the city button of home and onb-location draw the onb-hero drop pin (L01APin), not `mappin`."""

    def test_pins(self):
        home = read('CheinUI/Sources/L01Frame/L01HomeA1.swift')
        city = home[home.index('private func cityLabel(pin: Bool)'):home.index('// MARK: passport card')]
        self.assertIn('if pin { L01APin(style: .footnote) }', city)
        self.assertNotIn('systemImage: "mappin"', home)
        self.assertIn('icon: { L01APin(style: .body) }', home)
        onb = read('CheinUI/Sources/L01Frame/Onboarding.swift')
        self.assertIn('if symbol == "mappin" { L01APin(style: .caption) }', onb)
        self.assertIn('if symbol == "mappin" { L01APin(style: .body) }', onb)
        self.assertNotIn('Image(systemName: "mappin")', onb)
        self.assertIn('L01APin(style: .footnote)', onb)  # the onb-hero chip it copies


class StateIcons(unittest.TestCase):
    """Point 5: the signed-out person is filled everywhere; one state glyph size in L01TabState and L01SignedOut."""

    def test_filled_person(self):
        for path in ['L01Me.swift', 'Session.swift', 'L01ClubsKit.swift', 'ImpactSafety.swift']:
            text = read('CheinUI/Sources/L01Frame/' + path)
            self.assertNotIn('symbol: "person",', text, path)
            self.assertNotIn('var symbol = "person"\n', text, path)
        self.assertIn('var symbol = "person.fill"', read('CheinUI/Sources/L01Frame/L01ClubsKit.swift'))

    def test_one_glyph_size(self):
        kit = read('CheinUI/Sources/L01Frame/L01ClubsKit.swift')
        self.assertIn('static let font = Font.chein(.title2, weight: .semibold)', kit)
        tab = kit[kit.index('struct L01TabState: View {'):kit.index('enum L01StateGlyph {')]
        self.assertIn('.font(L01StateGlyph.font)', tab)
        self.assertNotIn('CheinPaperUnavailable(', tab)
        halo = kit[kit.index('struct L01HaloTile: View {'):]
        self.assertIn('.font(L01StateGlyph.font)', halo[:halo.index('.frame(width: Self.tile')])
        box = kit[kit.index('struct L01ClubsStateBox: View {'):kit.index('struct L01HaloTile: View {')]
        self.assertIn(': L01StateGlyph.font)', box)
        me = read('CheinUI/Sources/L01Frame/L01Me.swift')
        self.assertIn('L01TabState(\n                        symbol: "person.fill"', me)


class OnboardingHeadlines(unittest.TestCase):
    """Point 6: onb-hero (40/1.12) and onb-stamp (34/1.18) lines stand at the HTML's distance at normal sizes."""

    def test_headline_view(self):
        text = read('CheinUI/Sources/L01Frame/Onboarding.swift')
        view = text[text.index('struct L01OnbHeadline: View {'):text.index('// MARK: - 1 · onb-hero')]
        self.assertIn('static let natural: CGFloat = 1.45', view)
        self.assertIn('@ScaledMetric(relativeTo: .largeTitle) private var scale: CGFloat = 1', view)
        self.assertIn('if typeSize.isAccessibilitySize || lines.count < 2 {', view)
        self.assertIn('spacing: min(0, (lineHeight - Self.natural) * size * scale)', view)
        self.assertIn('.accessibilityElement(children: .ignore)', view)
        self.assertIn('.accessibilityAddTraits(.isHeader)', view)
        self.assertNotIn('clipped', view)
        self.assertNotIn('lineLimit', view)
        self.assertIn('size: 40, lineHeight: 1.12)', text)
        self.assertIn('size: 34, lineHeight: 1.18, tracking: 0.5)', text)
        # 40 * (1.12 - 1.45) = -13.2 pt: 58 pt -> 45 pt between the two baselines.
        self.assertAlmostEqual(40 * 1.45 + 40 * (1.12 - 1.45), 44.8, places=1)


class OfficialRoutesKilometres(unittest.TestCase):
    """Point 10: official-routes says 公里 in Chinese and km in English; roam-start and roam-map keep km."""

    def test_units(self):
        model = read('CheinUI/Sources/L03RoamLive/L03Model.swift')
        self.assertIn('lang: CheinLang, zhUnit: String = "公里") -> String {', model)
        self.assertIn('\\(lang == .en ? "km" : zhUnit) · \\(dur)"', model)
        wire = read('CheinUI/Sources/L03RoamLive/L03RoamLiveData.swift')
        self.assertIn('static func routeLine(_ route: L03Official, lang: CheinLang, zhUnit: String = "公里") -> String {', wire)
        self.assertIn('lang: lang, zhUnit: zhUnit)', wire)
        self.assertNotIn('parts.append("\\(kmText) km")', wire)
        self.assertIn('L03Wire.routeLine(route, lang: lang),', read('CheinUI/Sources/L03RoamLive/OfficialViews.swift'))
        self.assertIn('routeLine(official, lang: .zh, zhUnit: "km")', read('CheinUI/Sources/L03RoamLive/RoamStartView.swift'))
        self.assertIn('routeLine(route, lang: lang, zhUnit: "km")', read('CheinUI/Sources/L03RoamLive/RoamMapView.swift'))


class StatsKeepAGap(unittest.TestCase):
    """Point 11 (U10 lane): CheinPaperStats keeps 12 pt between figures; a figure that does not fit gets smaller;
    roam-passport and the roam intro sheet show 公里 as the label only."""

    def test_kit(self):
        kit = read('CheinUI/Sources/CheinDesign/CheinPaperKit.swift')
        stats = kit[kit.index('public struct CheinPaperStats: View {'):]
        stats = stats[:stats.index('\n}\n')]
        self.assertIn('static let gap: CGFloat = 12', stats)
        self.assertIn('HStack(alignment: .top, spacing: Self.gap) {', stats)
        self.assertNotIn('HStack(alignment: .top, spacing: 0)', stats)
        self.assertIn('GridItem(.flexible(), spacing: Self.gap, alignment: .leading)', stats)
        self.assertIn('.minimumScaleFactor(typeSize.isAccessibilitySize ? 0.5 : 0.6)', stats)
        self.assertIn('.accessibilityLabel(Text("\\(item.label) \\(item.value)\\(item.unit ?? "")"))', stats)

    def test_no_second_km(self):
        passport = read('CheinUI/Sources/L04Passport/PassportPage.swift')
        self.assertIn('CheinPaperStat(L04Copy.km.text(lang), value: km) { session.open(CheinLink.to("roam-history")) }', passport)
        intro = read('CheinUI/Sources/L01Frame/L01RoamIntroSheets.swift')
        self.assertIn('en: "km").text(lang), value: "12.6") {', intro)
        # roam-history keeps its km (the HTML has it there).
        self.assertIn('value: km, unit: "km")', read('CheinUI/Sources/L04Passport/HistoryPage.swift'))


class WidgetHowtoFigureFits(unittest.TestCase):
    """Point 12: the small widget of settings@widget-howto shows 17.4% whole."""

    def test_fits(self):
        text = read('CheinUI/Sources/CheinRoute/U3WidgetHowto.swift')
        art = text[text.index('struct U3WidgetHowtoSearchArt: View {'):text.index('private extension View {')]
        block = art[art.index('Text(verbatim: "17.4%")'):art.index('.frame(width: 52, height: 52')]
        self.assertIn('.lineLimit(1)', block)
        self.assertIn('.minimumScaleFactor(0.5)', block)


class ReportListShortDue(unittest.TestCase):
    """Point 14: report-list rows show the short due date; the detail keeps the long form."""

    def test_list_row(self):
        pages = read('CheinUI/Sources/L16Growth/ReportPages.swift')
        self.assertIn('rest: [L16ReportDate.short(report.created), report.due?.text(lang) ?? ""]', pages)
        self.assertIn('CheinCopy(zh: "\\(month)月\\(date)日 前出结论", en: "Due \\(names[month - 1]) \\(date)")', pages)
        live = read('CheinUI/Sources/L16Growth/L16LiveMap.swift')
        self.assertIn('due: live.decided ? nil : live.eta.flatMap(L16ReportDate.due)', live)
        self.assertIn('前给出结论', live)  # the detail page keeps the long form


if __name__ == '__main__':
    unittest.main()
