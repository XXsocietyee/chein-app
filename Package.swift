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
packageDependencies = [.package(url: "https://github.com/apple/swift-crypto.git", exact: "5.4.0")]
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

let package = Package(
    name: "QuestifyCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "QuestifyCore", targets: ["QuestifyCore"])],
    dependencies: packageDependencies,
    targets: [
        .target(name: "QuestifyCore", dependencies: coreDependencies, path: "Core", exclude: coreExclude, swiftSettings: swiftSettings),
        .testTarget(name: "QuestifyCoreTests", dependencies: ["QuestifyCore"] + coreDependencies, path: "Tests/CoreTests", exclude: testExclude, swiftSettings: swiftSettings)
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
