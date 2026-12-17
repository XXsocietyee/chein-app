# N1 — unit-test targets compile

Branch `native/n1`. Not pushed. Nothing removed, nothing restored.

The retired screens (commit `b5040145e`) took their tests with them. The 818 files still in `Tests/AppUnitTests`, the one UI test `Tests/AppUITests/NativeShellSmokeUITests.swift`, and the 27 CheinUI package tests do not name any of the 364 App types that commit deleted. Core tests (`Tests/CoreTests`, 1988 files) also do not. No test method was testing a deleted screen, so no file or method was deleted, and no App type was put back.

## Builds

`xb.sh` already passes `-scheme Questify`. A second `-scheme` is rejected (`option '-scheme' may only be provided once`). Each build below uses xb.sh's flags with a single scheme and `build-for-testing`. One build at a time. Log: `/Volumes/iOS_Dev_Drive/chein-build/n1-app.log` (last build overwrites it).

| Target | Result | Errors |
| --- | --- | --- |
| `QuestifyAppUnitTests` | BUILD SUCCEEDED | 0 |
| `QuestifyUITests` (only `NativeShellSmokeUITests`) | BUILD SUCCEEDED | 0 |
| `CheinUI-Package` (CheinAppTests + L01–L20 test targets) | BUILD SUCCEEDED | 0 |

Products:

- `dd-w19/.../Questify.app/PlugIns/QuestifyAppUnitTests.xctest`
- `dd-w19/.../QuestifyUITests-Runner.app/PlugIns/QuestifyUITests.xctest`
- `dd-w19-cheintest/.../Debug-iphonesimulator/{CheinAppTests,L01FrameTests…L20PlayTests}.xctest`

`CheinDesign` was not edited. `QuestifyCoreTests` (root `Package.swift`) was not in this lane's build list and was not compiled. Those files were not changed.
