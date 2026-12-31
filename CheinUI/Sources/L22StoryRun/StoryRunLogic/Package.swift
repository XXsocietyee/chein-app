// swift-tools-version: 6.0
import PackageDescription

// 掷骰一局的纯逻辑：不碰界面，Linux 上 `swift test` 直接跑。
// 每组一个目标加一个测试目标，互不等待。公用的只有 SRCore、SRSamples、SRSkins。
let v5: [SwiftSetting] = [.swiftLanguageMode(.v5)]
let groups = ["SRStory", "SRDice", "SRPet", "SRQuestions", "SRHeal", "SRFeel", "SRPetPick"]

let package = Package(
    name: "StoryRunLogic",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "StoryRunLogic", targets: ["SRCore", "SRSamples", "SRSkins"] + groups)],
    targets: [
        .target(name: "SRCore", swiftSettings: v5, linkerSettings: [.linkedLibrary("_FoundationICU", .when(platforms: [.linux]))]),
        .target(name: "SRSamples", dependencies: ["SRCore"], resources: [.copy("Resources/samples.json")], swiftSettings: v5),
        .target(name: "SRSkins", dependencies: ["SRCore"], swiftSettings: v5),
        .testTarget(name: "SRCoreTests", dependencies: ["SRCore", "SRSamples"], resources: [.copy("Resources/dice-run-cases.json")], swiftSettings: v5),
        .testTarget(name: "SRSkinsTests", dependencies: ["SRSkins"], swiftSettings: v5),
    ] + groups.flatMap { name -> [Target] in [
        .target(name: name, dependencies: ["SRCore", "SRSkins"], swiftSettings: v5),
        .testTarget(name: name + "Tests", dependencies: [.target(name: name), "SRSamples"], swiftSettings: v5),
    ] }
)
