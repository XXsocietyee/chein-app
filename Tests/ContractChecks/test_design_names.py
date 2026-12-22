"""Tests for check_design_names.py: small fixture trees in a temp folder, then the repository itself."""
import importlib.util
import os
import tempfile
import textwrap
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
_spec = importlib.util.spec_from_file_location("check_design_names", os.path.join(HERE, "check_design_names.py"))
names = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(names)

TOKENS = """
import SwiftUI

public enum CheinTextStyle {
    case caption
    case body
    case title1, largeTitle
}

public enum CheinColor {
    public static let accent = Color.red
    public static let textPrimary = Color.white
}

public enum CheinSpace {
    public static let side: CGFloat = 16
}

public struct CheinPalette: Sendable, Equatable {
    public enum Side: String, Sendable { case player, merchant }
    public let ground: Color
    public static let player = CheinPalette(ground: .black)
}

extension Font {
    public static func chein(_ style: CheinTextStyle, weight: Font.Weight? = nil) -> Font { .body }
}
"""

LANE_TEXT = """
import SwiftUI
import CheinDesign

struct L13Text: View {
    let copy: String
    var style: CheinTextStyle = .body
    var body: some View { Text(copy).font(.chein(style)) }
}
"""


class DesignNamesFixtureTests(unittest.TestCase):
    def run_on(self, files):
        """files: {relative path: swift source} -> list of 'path:line' findings."""
        with tempfile.TemporaryDirectory() as root:
            tree = {"CheinUI/Sources/CheinDesign/CheinTokens.swift": TOKENS,
                    "CheinUI/Sources/L13Orders/Components.swift": LANE_TEXT}
            tree.update(files)
            for rel, src in tree.items():
                path = os.path.join(root, rel)
                os.makedirs(os.path.dirname(path), exist_ok=True)
                with open(path, "w", encoding="utf-8") as handle:
                    handle.write(textwrap.dedent(src))
            return [f"{path}:{line}" for path, line, _ in names.check(root)]

    def test_headline_typo_is_found(self):
        found = self.run_on({"CheinUI/Sources/L01Frame/Sheets.swift": """
            import SwiftUI
            import CheinDesign

            struct Sheet: View {
                var body: some View {
                    Text("a")
                        .font(.chein(.headline))
                }
            }
            """})
        self.assertEqual(found, ["CheinUI/Sources/L01Frame/Sheets.swift:8"])

    def test_valid_uses_are_silent(self):
        found = self.run_on({"CheinUI/Sources/L01Frame/Ok.swift": """
            import SwiftUI
            import CheinDesign

            struct Ok: View {
                var body: some View {
                    VStack(spacing: CheinSpace.side) {
                        Text("a").font(.chein(.largeTitle, weight: .bold)).foregroundStyle(CheinColor.accent)
                        Text(Date(), style: .timer)
                        Text(CheinPalette.Side.player.rawValue)
                    }
                    .background(CheinPalette.player.ground)
                }
                let side = CheinPalette.Side.init(rawValue: "player")
                let type = CheinColor.self
            }
            """})
        self.assertEqual(found, [])

    def test_lane_text_and_text_style_arguments(self):
        found = self.run_on({"CheinUI/Sources/L13Orders/Rows.swift": """
            import SwiftUI
            import CheinDesign

            struct Row: View {
                var body: some View {
                    VStack {
                        L13Text(copy: "a", style: .title1)
                        L13Text(copy: "b", style: .headline)
                        Text("c", style: .headline)
                    }
                }
            }
            """})
        self.assertEqual(found, ["CheinUI/Sources/L13Orders/Rows.swift:9", "CheinUI/Sources/L13Orders/Rows.swift:10"])

    def test_member_added_in_an_extension_elsewhere_is_not_reported(self):
        found = self.run_on({
            "CheinUI/Sources/L20Play/Extra.swift": """
                import SwiftUI
                import CheinDesign

                extension CheinColor {
                    static let gold = Color.yellow
                    static func tint(_ x: Double) -> Color { .red }
                }
                extension CheinPalette.Side {
                    static var fallback: Self { .player }
                }
                """,
            "App/Use.swift": """
                import CheinDesign
                let a = CheinColor.gold
                let b = CheinColor.tint(0.5)
                let c = CheinPalette.Side.fallback
                let d = CheinColor.silver
                """})
        self.assertEqual(found, ["App/Use.swift:6"])

    def test_nested_type_is_a_member_and_its_cases_are_checked(self):
        found = self.run_on({"App/Nested.swift": """
            import CheinDesign
            let a: CheinPalette.Side = CheinPalette.Side.merchant
            let b = CheinPalette.Side.playr
            """})
        self.assertEqual(found, ["App/Nested.swift:4"])

    def test_private_typealias_shadows_the_design_type(self):
        found = self.run_on({
            "CheinUI/Sources/L18Publish/Kit.swift": """
                import SwiftUI
                import CheinDesign

                enum L18TpmInk {
                    static let gold = Color.yellow
                    static let accent = Color.red
                }
                private typealias CheinColor = L18TpmInk
                """,
            "CheinUI/Sources/L18Publish/Pricing.swift": """
                import SwiftUI
                import CheinDesign

                private typealias CheinColor = L18TpmInk

                let a = CheinColor.gold
                let b = CheinColor.textPrimary
                """,
            "CheinUI/Sources/L18Publish/Plain.swift": """
                import CheinDesign
                let c = CheinColor.gold
                """})
        # In Pricing.swift CheinColor means L18TpmInk (gold yes, textPrimary no); Plain.swift sees the design type.
        self.assertEqual(found, ["CheinUI/Sources/L18Publish/Plain.swift:3",
                                 "CheinUI/Sources/L18Publish/Pricing.swift:8"])

    def test_private_enum_shadows_the_design_type(self):
        found = self.run_on({"CheinUI/Sources/L02Discover/Merchant.swift": """
            import SwiftUI
            import CheinDesign

            private enum CheinColor {
                static let ink = Color.black
            }

            let a = CheinColor.ink
            let b = CheinSpace.side
            """})
        self.assertEqual(found, [])

    def test_comments_and_strings_are_ignored_but_interpolation_is_checked(self):
        found = self.run_on({"App/Strings.swift": """
            import CheinDesign
            // CheinColor.nope and .chein(.headline)
            /* CheinColor.nope2 /* nested CheinSpace.nope */ still comment .chein(.headline) */
            let a = "CheinColor.nope3 .chein(.headline)"
            let b = #"CheinColor.nope4 \\(CheinColor.nope5)"#
            let c = \"\"\"
                CheinSpace.nope6 "quoted" .chein(.headline)
                \"\"\"
            let d = "value \\(CheinColor.missing) and \\("CheinColor.inner")"
            """})
        self.assertEqual(found, ["App/Strings.swift:10"])

    def test_type_inheriting_an_unknown_protocol_stays_silent(self):
        found = self.run_on({"CheinUI/Sources/CheinDesign/Host.swift": """
            import UIKit
            public final class CheinHostView: UIView {}
            """, "App/Host.swift": """
            import CheinDesign
            let a = CheinHostView.layerClass
            """})
        self.assertEqual(found, [])


class DesignNamesRepositoryTest(unittest.TestCase):
    def test_repository_has_no_findings(self):
        findings = names.check(ROOT)
        self.assertEqual([f"{p}:{line}: {msg}" for p, line, msg in findings], [])


if __name__ == "__main__":
    unittest.main()
