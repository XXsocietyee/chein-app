# Linux shims for QuestifyCore

Used only by the job `core-linux` in `.github/workflows/ios-tests-hosted.yml` (start it with
`suites=core-linux`). `Package.swift` adds everything here behind `#if os(Linux)`; on macOS and in
Xcode the package has exactly its two targets, no dependency and no extra setting, and
`Questify.xcodeproj` does not see this folder.

## Modules

| Module | What it is on Linux | What Core uses |
|---|---|---|
| `CryptoKit` | re-exports `Crypto` from apple/swift-crypto 5.4.0 (cloned at a fixed commit by `fetch_swift_crypto.sh`) | SHA256, HMAC, keys: the real implementation |
| `Combine` | `ObservableObject` + `@Published` storage only | stored state of view models |
| `os` | `OSAllocatedUnfairLock` (a real lock); signposts that record nothing | locking, Instruments intervals |
| `zlib` | system zlib (`zlib1g-dev`) under Apple's module name | raw inflate in the qmod inspector |
| `LinuxPrelude` | imported into every Core and test file (`-import-module`) | what Apple's `import Foundation` also brings: Combine, CoreFoundation, Observation, URLRequest/URLSession; plus the few gaps listed in the file |

Rules: a shim either does what the real module does for Core's calls, or the API is missing so the
build stops, or it stops the test (`preconditionFailure`). It never returns a made-up success.

`Security` and `Darwin` have no shim: a module with that name would turn `canImport(Security)` /
`canImport(Darwin)` on and pull Keychain and Apple-only file code into the Linux build. The two
Core files that needed them got `#if canImport(...)` branches instead (see `Package.swift` and the PR).

## How the job runs the tests

1. `fetch_swift_crypto.sh`, then `swift build --build-tests`. SwiftPM then writes its XCTest list,
   which does not compile for `@MainActor` classes that have both sync and async tests (Swift 6.3
   on Linux), so this pass ends red at that one generated file. Real compile errors show up here.
2. `make_linux_test_entry.py` copies SwiftPM's list into `Runner/`, writes the element type out,
   and adds `XCTMain`. It checks that no test is added or dropped.
3. `QUESTIFY_LINUX_TEST_RUNNER=1 swift build --product QuestifyCoreLinuxTestRunner`: the same test
   sources as a library plus that runner.
4. `run_linux_tests.py` runs one process per XCTest class, 4 at a time, then the swift-testing
   (`@Test`) tests in one process, and writes one xUnit file. A crash or timeout fails the test
   that was running; the rest of that class then runs one test per process. It sets
   `XCTestConfigurationFilePath` as Apple's xctest does (Core's `W8Text` reads it).
5. `check_known_failures.py` passes when every failure is in `linux-known-failures.txt`, and warns
   when a listed test passes.

`linux-known-failures.txt`: tests that fail on Linux only, each with the reason.
