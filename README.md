# 城瘾 Chengyin · native iOS

Repository: [XXsocietyee/chein-app](https://github.com/XXsocietyee/chein-app). Backend:
[XXsocietyee/chengyin](https://github.com/XXsocietyee/chengyin). The old `liboyang42-cpu/hengyin` and
`liboyang42-cpu/chengyin-ios` repositories are retired; their `main` / `migration/native-ios` branches are not used.

Current baseline (SHAs, branches, CI runs, TestFlight build): [docs/questify-2026/BASELINE.md](docs/questify-2026/BASELINE.md).

## Branches

| Branch | Role |
|---|---|
| `native/launch-1217` | Release branch for 1.0.0. Lanes merge into it. |
| `swift/cheinui-only` | CheinUI integration branch. |
| `crit/*`, `cursor/*`, `cloud/*` | Lane branches, merged by the release lane. |

## Architecture

- `CheinUI/` — Swift package holding the player UI, one target per lane (`L01Frame` … `L20Play`), plus
  `CheinDesign` (tokens), `CheinRoute`, `CheinAssets` and `CheinApp` (root). No `Core` types inside CheinUI.
  See [CheinUI/README.md](CheinUI/README.md).
- `App/` — the app target: composition root, `AppSession`, and `CheinDataL*Live.swift` live providers that
  feed each CheinUI lane from real services.
- `Core/` — pure-Swift domain, contracts and HTTP services (`QuestifyCore` package, tested with `swift test`).
- `Tests/` — `CoreTests` (SwiftPM), `AppUnitTests` (4 shard schemes), `AppUITests`, `ContractChecks` (Python).
- `maestro/` — end-to-end flows. `proto/` — HTML prototypes; new pages are reviewed there first.
- `Questify.xcodeproj` is generated: `python3 tools/generate_project.py`.

## CI

| Workflow | When | What |
|---|---|---|
| `cheinui-compile.yml` | PRs to `swift/cheinui-only` / `native/launch-*`; pushes to `crit/**`, `native/launch-*`; manual | Debug simulator build of the app (includes CheinUI), no signing |
| `ios-tests-hosted.yml` | Manual; nightly on the default branch | CheinUI package tests, `swift test` CoreTests, AppUnitTests shards 01–04 on GitHub-hosted `macos-26` |
| `ios-ci.yml` | Manual; PRs to `rc/**` | Self-hosted `xcode-27` runner |

[Theme creation and play](docs/questify-2026/THEME-RUNTIME.md)

Test triage: [docs/questify-2026/TEST-TRIAGE.md](docs/questify-2026/TEST-TRIAGE.md).
Crash/hang reporting: [docs/questify-2026/METRICKIT.md](docs/questify-2026/METRICKIT.md).
Release and TestFlight: [docs/release/LAUNCH-STATUS.md](docs/release/LAUNCH-STATUS.md), [docs/release/TESTFLIGHT.md](docs/release/TESTFLIGHT.md).

## Build

```sh
python3 tools/generate_project.py
xcodebuild -project Questify.xcodeproj -scheme Questify -configuration Debug \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
swift test                      # CoreTests
```

Debug builds talk to the TEST backend only. Release builds talk to production.
