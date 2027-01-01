"""python3 checks/ending/linux.py /path/to/chengyinhub-xcx  (Swift 6, Node 18+)"""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent
lane = here.parents[1]
logic = lane / "StoryRunLogic"
story = logic / "Sources/SRStory"
tests = logic / "Tests/SRStoryTests"

# 原包的正文分词使用 Apple CFStringTokenizer。这个独立测试包只引用结局及其依赖。
with tempfile.TemporaryDirectory(prefix="a5-") as space:
    root = Path(space)
    expected = root / "expected.json"
    with expected.open("wb") as output:
        subprocess.run(["node", here / "compare.cjs", sys.argv[1], logic / "Sources/SRSamples/Resources/samples.json"],
                       stdout=output, check=True)

    (root / "Sources/SRStory").mkdir(parents=True)
    (root / "Tests").mkdir()
    for name in ["SRCore", "SRSamples"]:
        (root / "Sources" / name).symlink_to(logic / "Sources" / name)
    files = ["StoryContracts", "Host/StoryWeave", "Bar/StoryBarLayout", "Bar/StoryHudLogic", "Bar/StoryRadarLogic",
             "Ending/StoryEndingText", "Ending/StoryEndingCarry", "Ending/StoryPassportBook", "Ending/StoryTrip",
             "Tools/StoryToolsRows", "Tools/StoryToolsBag", "Tools/StoryToolsRead",
             "Card/StoryCardWords", "Card/StoryCardDice", "Card/StoryCardLayout", "Card/StoryCardSpin"]
    for src in [story / (f + ".swift") for f in files] + [lane / "Dice/Shared/Logic/SRWrap.swift", lane / "Route/Logic/SRRouteMap.swift"]:
        (root / "Sources/SRStory" / src.name).symlink_to(src)
    for name in ["StoryTripTests", "EndingLogicTests", "ToolsTests", "CardReference", "CardTests"]:
        (root / "Tests" / (name + ".swift")).symlink_to(tests / (name + ".swift"))
    (root / "Tests/MiniProgramTests.swift").symlink_to(here / "MiniProgramTests.swift")

    # StoryContracts 导入 CoreGraphics，Linux 的 CGRect 等来自 Foundation。
    (root / "CoreGraphics.swift").write_text("@_exported import Foundation\n")
    subprocess.run(["swiftc", "-emit-module", "CoreGraphics.swift"], cwd=root, check=True)
    (root / "Package.swift").write_text("""// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "Ending", targets: [
    .target(name: "SRCore"),
    .target(name: "SRSamples", dependencies: ["SRCore"], resources: [.copy("Resources/samples.json")]),
    .target(name: "SRStory", dependencies: ["SRCore"]),
    .testTarget(name: "EndingTests", dependencies: ["SRStory", "SRSamples"], path: "Tests")
], swiftLanguageModes: [.v5])
""")
    subprocess.run(["swift", "test", "-j", "4", "-Xswiftc", "-use-ld=lld", "-Xswiftc", "-I", "-Xswiftc", root],
                   cwd=root, env={**os.environ, "A5_ORACLE": str(expected)}, check=True)
