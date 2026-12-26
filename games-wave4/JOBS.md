# Jobs

## 1 AR reveal (显形) in play stops. Owner's decision: it stays in 1.0. Most urgent.
Owns: the five files named in COMMON.md, a new App/PlayLiveReveal.swift, App/PlayKitSpatialRevealView.swift.
Today it works only in the old play page: CameraKits.swift (about line 1172) -> PlayKitSpatialRevealButton, with the Release approval in ReviewedPlayerWriteLeases.swift (playSpatialApproval). CheinDataL19GamesLive.swift reads neither OVERLAY nor arMode, so a scan stop on play-session ends without the reveal.
Do: after a CONFIRMED scan on play-session offer the reveal with picture, model, marker and mode from the server's segment. Reuse PlayKitSpatialRequest with session.playKitSpatialApproval, so that only approved hosts load; reuse the existing button and surface. AR is display only and never counts as arriving. No AR on the phone, camera refused, load failed: the picture is shown, with one short line, and the stop goes on. Ask for the camera only on the player's tap; check the purpose text in Config/Base.xcconfig and Resources/InfoPlist.xcstrings covers this use in both languages. No sample config in Release. The scan-entry AR and the preview-only L20Play page stay out. It must also be reachable again when the player reopens the finished stop, if the server still sends the segment. Keep the Release registration as it is unless it is missing something; name it in the pull request, review checks it.
Test: segment with and without OVERLAY, unapproved host, unsupported phone, refused camera.

## 2 Teammates on the run map
Owns: TeamTrailRows and TeamTrailHost in App/PlayerGapViews.swift, App/PlayLiveTeamTools.swift, a new file.
Today teammates' dots fill only while the 队友位置 page is open: the sink (cityOrientationTeamsSink) is set inside TeamTrailRows. Do: once the player has agreed to share, the dots stay up to date on the run map while the run page is in front, and clear when sharing stops, runs out, the team is left, or the member changes. No request before consent, none in the background, no faster than today's rhythm, never two pollers. Privacy: nothing is recorded that is not recorded today.

## 3 Sensor stops without a working sensor
Owns: App/PlayKitNativeSensorProvider.swift, App/PlayKitSensorChallengeView.swift, App/RuntimePlayKitSensorProvider.swift, App/NativeR2/Games/NativeGameSensorKit.swift.
Compass, shake, quiet hold, shout, countdown on play-session: a phone without the sensor, a refused microphone or motion permission, an interrupted sensor, a call coming in. Every kind needs a clear way on that the server accepts; for the compass the mini-program and the approved HTML let the dial be turned by hand. If the server does not accept a hand-made result, say so and offer only what it does accept.

## 4 Player tags, preferences, tasks and downloads
Owns: App/PlayPreferenceViews.swift, App/PlayInPlayTools.swift, App/PlayGapMiscSurfaces.swift.
Open points: life-OS tags (confirm, correct, revoke) have no way in from play-session; the downloads entry offers something although the server names no file; the task list is read only. For each: is it reachable, does the server send what it needs, is there a finished view? Make it whole or take the entry away. New menu rows go under Lines for the lead.

## 5 Story choices and chapters
Owns: L19StoryFork.swift, L19StoryRun.swift, L19StoryRules.swift, L19Chapter.swift, L19ChapterPage.swift, L19Narration.swift, App/PlayLiveStoryTools.swift.
A story choice is remembered only on the phone. Check what the server already returns or accepts for it, and whether reinstalling, a second phone, another member on the same phone or a restarted run shows a wrong branch. Repair with existing routes only. Also: chapters, narration and story pictures at failed load, slow load, offline, empty text, largest text.

## 6 Frame of the city games (TestFlight only)
Owns: L19GameShell.swift, L19GameBack.swift, L19GameGuard.swift, L19GameKeeper.swift, L19GameLoading.swift, L19GameMaps.swift, L19GamePause.swift, L19GameReport.swift, L19GameTidy.swift, L19LanguageNotice.swift.
The HTML is not touched. Check the app's frame: wording of the leave question (short, says what is lost and what is kept), a killed web process, back from the background after a long time, memory warning, no network at first start, refused location, phone call, rotation, largest text, VoiceOver order, the black strip behind the status bar where the game draws its map under it. The App Store build must have no way to the games. Draft 1311 already changes L19GameTidy.swift: leave its lines alone.

## 7 Scored orienteering run
Owns: App/NativeR2/CityOrientation/*, App/OrientScore*.swift, App/OrientLobbyTeamsView.swift, App/TeamOrientBoardView.swift, App/PlayWalkModeView.swift.
Follow the real tap path of a scored run: start, punch, hint, score, ranking, appeal, finish. Check wrong or missing states, double taps, a run ended by the leader, lost network, location refused or approximate. Known: 时长 shows --:-- on a walk resumed after a restart, because pauses are not saved; save the walked seconds with each step, never invent time. Do not touch the team map sink, job 2 needs it.

## 8 Checks, help and finish
Owns: App/PlayRuntimeGapViews.swift, App/PlayLiveStopHelp.swift, App/PlayHelpLadderPanel.swift, App/PlayLiveFinish.swift, L19FinishRecord.swift, App/PlayLiveShopStop.swift.
Known: if the route version changes while the 检定 request runs, the cancelled request counts as asked and no check shows until the page is reopened; a plain reset in the catch is not enough, the new task may start first. Also: in themes with tasks the server can want the arrival before the special game (reason NOT_ARRIVED; the mini-program has _questAwaitsArrival); find out whether play-session handles it. Then help steps, finish page, record and shop stop: failed, slow, offline, repeated tap, largest text.
