// swift-tools-version: 5.9
import PackageDescription

// Pure domain tests can run without an iOS simulator. UI remains in the Xcode app target.
var coreDependencies: [Target.Dependency] = []
var coreExclude: [String] = []
var testExclude: [String] = []
var packageDependencies: [Package.Dependency] = []
var extraTargets: [Target] = []
var swiftSettings: [SwiftSetting] = []

#if os(Linux)
// Linux only (CI early signal, see Tests/LinuxShims/README.md). On macOS and in Xcode none of
// this exists: the package keeps exactly the two targets below and has no dependency.
// apple/swift-crypto 5.4.0, cloned at a fixed commit by Tests/LinuxShims/fetch_swift_crypto.sh
// (the contract checks allow no remote package in this file).
packageDependencies = [.package(path: ".build/linux-deps/swift-crypto")]
extraTargets = [
    .target(name: "CryptoKit", dependencies: [.product(name: "Crypto", package: "swift-crypto")], path: "Tests/LinuxShims/CryptoKit"),
    .target(name: "Combine", path: "Tests/LinuxShims/Combine"),
    .target(name: "os", path: "Tests/LinuxShims/os"),
    .systemLibrary(name: "zlib", path: "Tests/LinuxShims/zlib"),
    .target(name: "LinuxPrelude", dependencies: ["Combine"], path: "Tests/LinuxShims/LinuxPrelude"),
]
coreDependencies = ["CryptoKit", "Combine", "os", "zlib", "LinuxPrelude"]
// What Apple's Foundation re-exports (Combine, CoreFoundation, URLRequest and friends), in every file.
swiftSettings = [.unsafeFlags(["-Xfrontend", "-import-module", "-Xfrontend", "LinuxPrelude"])]
coreExclude = LinuxShimLists.coreExclude
testExclude = LinuxShimLists.testExclude
#endif

#if os(Linux)
// Pass 2 of the Linux job (QUESTIFY_LINUX_TEST_RUNNER=1): the tests are a plain library and a small
// executable runs them from the list SwiftPM generated in pass 1 (see Tests/LinuxShims/README.md).
let linuxTestRunner = Context.environment["QUESTIFY_LINUX_TEST_RUNNER"] == "1"
#else
let linuxTestRunner = false
#endif
let testTarget: Target = linuxTestRunner
    ? .target(name: "QuestifyCoreTests", dependencies: ["QuestifyCore"] + coreDependencies, path: "Tests/CoreTests", exclude: testExclude,
              swiftSettings: swiftSettings, linkerSettings: [.linkedLibrary("XCTest")])
    : .testTarget(name: "QuestifyCoreTests", dependencies: ["QuestifyCore"] + coreDependencies, path: "Tests/CoreTests", exclude: testExclude, swiftSettings: swiftSettings)
if linuxTestRunner {
    extraTargets.append(.executableTarget(name: "QuestifyCoreLinuxTestRunner", dependencies: ["QuestifyCoreTests"], path: "Tests/LinuxShims/Runner"))
}

let package = Package(
    name: "QuestifyCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "QuestifyCore", targets: ["QuestifyCore"])],
    dependencies: packageDependencies,
    targets: [
        .target(name: "QuestifyCore", dependencies: coreDependencies, path: "Core", exclude: coreExclude, swiftSettings: swiftSettings),
        testTarget
    ] + extraTargets
)

#if os(Linux)
/// Files left out of the Linux build only, one reason each. Never used on macOS.
enum LinuxShimLists {
    static let coreExclude: [String] = [
        "KeychainItemProtection.swift",  // Keychain constants (Security); used only by App/, nothing in Core or its tests
    ]
    static let testExclude: [String] = [
        "CityAcquisitionPortBoundaryTests.swift",  // builds CityAcquisitionTests() as a helper; corelibs XCTestCase has no init()
    ]
}
#endif
