# Linux shims for QuestifyCore

Used only by `swift test` on Linux (job `core-linux` in `.github/workflows/ios-tests-hosted.yml`).
`Package.swift` adds these targets behind `#if os(Linux)`; on macOS and in Xcode the package has
exactly its two targets and no dependency, and `Questify.xcodeproj` does not see this folder.

| Module | What it is on Linux | What Core uses |
|---|---|---|
| `CryptoKit` | re-exports `Crypto` from apple/swift-crypto (pinned exact) | SHA256, HMAC, keys: the real implementation |
| `Combine` | `ObservableObject` + `@Published` storage only | stored state of view models |
| `os` | `OSAllocatedUnfairLock` (a real lock), signposts that record nothing | locking, Instruments intervals |
| `zlib` | system zlib (`zlib1g-dev`) under Apple's module name | raw inflate in the qmod inspector |

Rules: a shim either does what the real module does for Core's calls, or the API is missing so the
build stops. It never returns a made-up success. Anything not listed is absent on purpose.

`Security` and `Darwin` have no shim: a module with that name would turn `canImport(Security)` /
`canImport(Darwin)` on and pull Keychain and Apple-only file code into the Linux build.

`linux-known-failures.txt`: tests that fail on Linux only, each with the reason (see that file).
