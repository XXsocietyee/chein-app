"""Wallet, invoices and passes look like the approved HTML (batch 29, ui-3 look-wallet brief 12-24).

One test per point of the brief. Each fails when its fault comes back.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WALLET = ROOT / "CheinUI/Sources/L14Wallet"
PASSES = ROOT / "CheinUI/Sources/L12Passes"


def read(path):
    return path.read_text(encoding="utf-8")


def struct_body(text, name):
    start = text.index(f"struct {name}")
    depth = 0
    for index in range(text.index("{", start), len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[start:index + 1]
    raise AssertionError(f"{name} has no closing brace")


class LookWallet1224(unittest.TestCase):
    def test_1_invoice_apply_disabled_button_fades_once(self):
        # One fade of the finished button at the app's one disabled opacity (CheinButton.disabledOpacity, 0.46, ui-3 on
        # #1106), not 35 % on the capsule and again on the word.
        body = struct_body(read(WALLET / "L14Chrome.swift"), "L14PrimaryButton")
        fades = re.findall(r"\.opacity\(([^\n]*)\)", body)
        disabled = [f for f in fades if "enabled" in f]
        self.assertEqual(disabled, ["enabled || busy ? 1 : CheinButton.disabledOpacity"], "one disabled fade")
        self.assertRegex(body, r"\.compositingGroup\(\)\s*\n\s*\.opacity\(enabled \|\| busy \? 1 : CheinButton\.disabledOpacity\)")
        self.assertNotIn("0.35", body)

    def test_2_invoice_detail_issuer_opens_nothing_without_a_club_id(self):
        # The approved 开票单位 row opens club-detail only when the issuer is a known club (`orgRow`). The invoice answer
        # (InvoiceLaunchApplication) carries `issuerName` only; an order's `issuerId` is the invoicing entity, not a
        # club. So the row stays plain: no chevron, no action, never a sample club. When the server adds a club id,
        # pass it through and give the row its chevron; this check then needs the id to be the condition.
        contract = read(ROOT / "Core/InvoiceLaunchContracts.swift")
        application = contract[contract.index("public struct InvoiceLaunchApplication"):]
        application = application[:application.index("public init(from decoder")]
        has_club = re.search(r"\b(club|organization|org)Id\b", application, re.I) is not None
        invoices = read(WALLET / "L14Invoices.swift")
        row = re.search(r"if issuerShown \{\n(.*?)\n\s*\}\n", invoices, re.S)
        self.assertIsNotNone(row, "issuer row moved")
        if has_club:
            self.assertIn("club-detail", row.group(1), "the answer has a club id: the row opens the club")
            self.assertIn("chevron: true", row.group(1))
        else:
            self.assertNotIn("chevron", row.group(1), "no club id in the answer: the 开票单位 row opens nothing")
            self.assertNotIn("session.go", row.group(1))
            self.assertNotIn("{", row.group(1).split("L14InvoiceRow(", 1)[1], "no action closure on the issuer row")

    def test_3_switched_off_main_buttons_fade_once(self):
        # Every main button in L12Passes / L14Wallet that a page switches off by hand fades the finished button once:
        # `.compositingGroup()` right before one `.opacity(... ? 1 : CheinButton.disabledOpacity)`. Kit styles (CheinDockButtonStyle,
        # CheinCapsuleButton) fade `.disabled` themselves through CheinDisabledLook.
        wrong = []
        for folder in (WALLET, PASSES):
            for path in sorted(folder.glob("*.swift")):
                lines = read(path).splitlines()
                for number, line in enumerate(lines, 1):
                    match = re.search(r"\.opacity\(\s*\(?\s*!?(ready|enabled|canSubmit|isEnabled|valid)\b[^\n]*\)", line)
                    if not match:
                        continue
                    previous = lines[number - 2].strip() if number > 1 else ""
                    composited = line[:match.start()].rstrip().endswith(".compositingGroup()") or previous == ".compositingGroup()"
                    if not composited or "CheinButton.disabledOpacity)" not in line:
                        wrong.append(f"{path.relative_to(ROOT).as_posix()}:{number}")
        self.assertEqual(wrong, [], "a switched-off main button: .compositingGroup().opacity(x ? 1 : CheinButton.disabledOpacity)")
        gift = read(PASSES / "GiftScreen.swift")
        self.assertIn(".compositingGroup()\n                    .opacity(ready ? 1 : CheinButton.disabledOpacity)", gift)

    def test_4_missing_cover_is_the_dark_card(self):
        # A missing, loading or failed cover is CheinPaper.card with the symbol in CheinPaper.ink2, not a light fill.
        light = re.compile(r"CheinColor\.(secondaryFill|tertiaryFill|raised)|CheinPaper\.raised|Color\.gray|\.systemGray")
        cover = struct_body(read(PASSES / "L12PassesData.swift"), "L12Cover")
        self.assertIsNone(light.search(cover), "a light fill behind the cover")
        self.assertIn("CheinRemotePicture(url: url, symbol: \"ticket\", fill: CheinPaper.card, ink: CheinPaper.ink2)", cover)
        self.assertIn("CheinPicturePlaceholder(.noAddress, symbol: \"ticket\", fill: CheinPaper.card, ink: CheinPaper.ink2)", cover)
        # No other picture stand-in in these modules draws a light fill.
        wrong = []
        for folder in (WALLET, PASSES):
            for path in sorted(folder.glob("*.swift")):
                for number, line in enumerate(read(path).splitlines(), 1):
                    if re.search(r"CheinRemotePicture\(|CheinPicturePlaceholder\(", line) and light.search(line):
                        wrong.append(f"{path.relative_to(ROOT).as_posix()}:{number}")
        self.assertEqual(wrong, [])

    def test_5_an_error_says_what_failed(self):
        # Every error state in L12Passes / L14Wallet is the module's state view (L12Unavailable / L12RetryStatus,
        # L14StateBox.failed) with a title that names what failed, 检查网络后重试, 重试. A bare 加载失败 is the fault.
        l14 = read(WALLET / "L14Copy.swift")
        titles = re.findall(r"static let (\w+NotLoaded) = CheinCopy\(zh: \"([^\"]*)\"", l14)
        self.assertGreaterEqual(len(titles), 8)
        for name, zh in titles:
            self.assertTrue(zh.endswith("加载失败") and zh != "加载失败", f"L14Copy.{name} says what failed: {zh}")
        for path in sorted(WALLET.glob("*.swift")):
            for name in re.findall(r"L14StateBox\.failed\(session, title: L14Copy\.(\w+)\)", read(path)):
                self.assertIn(name, dict(titles), f"{path.name}: L14Copy.{name}")
        gap = read(PASSES / "StateGapCopy.swift")
        self.assertNotIn('CheinCopy(zh: "加载失败"', gap)
        errors = 0
        for path in sorted(PASSES.glob("*.swift")):
            text = read(path)
            self.assertNotIn("r2LoadFailed", text, path.name)
            for block in re.findall(r"L12(?:Unavailable|RetryStatus)\((.*?)\)\s*\{", text, re.S):
                if "wifi.slash" not in block:
                    continue
                self.assertIn("r2CheckNetwork", block, path.name)
                self.assertIn("r2TryAgain", block, path.name)
                title = re.search(r"title: L12Copy\.(\w+)", block).group(1)
                zh = re.search(rf"static let {title} = CheinCopy\(zh: \"([^\"]*)\"", gap)
                self.assertIsNotNone(zh, f"{path.name}: L12Copy.{title}")
                self.assertNotEqual(zh.group(1), "加载失败", f"{path.name}: L12Copy.{title}")
                errors += 1
        self.assertGreaterEqual(errors, 7, "the L12 error states moved")

    def test_6_membership_key_cell_is_the_frame(self):
        # `.r2ta-gk{width:100%;aspect-ratio:5/4;background-size:600% 400%}`: one sprite cell is the whole frame. A fixed
        # square (`size * 2 - 8` = 312 pt in a ~272 pt frame) cut the key at top and bottom (b27-p4, ui-3 on #1106).
        art = read(PASSES / "KeyArt.swift")
        sprite = struct_body(art, "L12KeySprite")
        self.assertIn("let cell: CGSize", sprite)
        self.assertNotIn("box", sprite)
        self.assertIn(".frame(width: cell.width, height: cell.height)", sprite)
        self.assertIn("cell.width * CGFloat(L12KeySprite.columns), height: cell.height * CGFloat(L12KeySprite.rows)", sprite)
        self.assertIn(".offset(x: -column * cell.width, y: -row * cell.height)", sprite)
        spin = art[art.index("case .spin:"):art.index("case .intro, .idle:")]
        self.assertIn("GeometryReader", spin)
        self.assertIn("cell: proxy.size", spin)
        self.assertNotIn("size * 2", art)

    def test_7_nav_trailing_button_is_one_circle(self):
        # The L12Nav trailing button (market 兑换码 and every page with `trailingSymbol`) is its own 44 pt glass circle:
        # the iOS 26 shared bar glass behind it is hidden, or a disc sits inside a second glass (b27-p4, ui-3 on #1106).
        chrome = read(PASSES / "Chrome.swift")
        nav = struct_body(chrome, "L12Nav")
        trailing = nav[nav.index("if let trailingSymbol, let trailingAction"):]
        self.assertIn("CheinPaperGlassStyle(.circle)", trailing)
        self.assertIn(".frame(width: CheinHit.minimum, height: CheinHit.minimum)", trailing)
        self.assertRegex(trailing, r"\}\s*\n\s*(//[^\n]*\n\s*)?\.l12OwnGlass\(\)")
        helper = chrome[chrome.index("func l12OwnGlass()"):]
        helper = helper[:helper.index("\n}\n")]
        self.assertIn("if #available(iOS 26.0", helper)
        self.assertIn("self.sharedBackgroundVisibility(.hidden)", helper)

    def test_8_start_game_passes_the_registration_id(self):
        # 开始游戏 on a live participation passes play-session the record's registration id (plain digits) so the
        # finish page can show 同行席位; missing or not digits: no key (ui-3 on #1106). The sample path is unchanged.
        detail = read(PASSES / "ParticipationDetailScreen.swift")
        play = detail[detail.index("enum L12ParticipationPlay"):]
        params = play[play.index("static func params"):play.index("static func registrationID")]
        self.assertIn('params["registrationId"] = registration', params)
        self.assertIn("registrationID(record.id)", params)
        gate = play[play.index("static func registrationID"):]
        gate = gate[:gate.index("\n    }\n")]
        self.assertIn("!raw.isEmpty", gate)
        self.assertIn('raw.unicodeScalars.allSatisfy({ ("0"..."9").contains($0) })', gate)
        self.assertIn('guard let feed else { return ["id": record.id] }', detail)
        self.assertIn('session.open(CheinLink.to("play-session"), params: params)', detail)
        # The rule, applied to the cases the comment names.
        allowed = lambda raw: bool(raw) and all("0" <= c <= "9" for c in raw)
        self.assertEqual([allowed(x) for x in ["42", "", "r42", "4 2", "４２", "-1"]], [True, False, False, False, False, False])

    def test_9_no_list_mixes_icon_and_well_rows(self):
        # One `r2-lead.ic` per list: neighbouring rows of an L12PaperList do not mix the 30 pt `.icon` tile with the
        # 36 pt `.well` (tile, text and rule stood elsewhere on 取消报名, review on #1106).
        mixed = []
        for path in sorted(PASSES.glob("*.swift")):
            text = read(path)
            for match in re.finditer(r"L12PaperList(?:\([^)]*\))?\s*\{", text):
                depth, end = 0, match.end() - 1
                for end in range(match.end() - 1, len(text)):
                    if text[end] == "{":
                        depth += 1
                    elif text[end] == "}":
                        depth -= 1
                        if depth == 0:
                            break
                block = text[match.end():end]
                if "lead: .icon(" in block and "lead: .well(" in block:
                    mixed.append(f"{path.relative_to(ROOT).as_posix()}:{text.count(chr(10), 0, match.start()) + 1}")
        self.assertEqual(mixed, [])
        detail = read(PASSES / "ParticipationDetailScreen.swift")
        self.assertIn('CheinPaperA1Row(lead: .well("trash"), title: L12Copy.cancelSignup.text(lang),', detail)
        cancel = detail[detail.index('lead: .well("trash")'):]
        self.assertIn("destructive: true", cancel[:cancel.index("action:")])


if __name__ == "__main__":
    unittest.main()
