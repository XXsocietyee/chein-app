# Jobs of wave 6

Files not named under a job have no owner in this wave: lines for them go to the lead. `Questify.xcodeproj/project.pbxproj` belongs to job 1; everyone else gives the lead the names of new App or Tests/AppUnitTests files to register (files in CheinUI and Core need no registration).

## 1 Take the unused music out
Owns: App/PlayBackgroundMusic.swift, App/ChapterVideoCover.swift, App/FreeExplorationViews.swift, App/PlatformConsumerViews.swift, App/MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift, App/PlayExperienceView.swift, CheinUI/Sources/L19Games/L19Sheets.swift, project.pbxproj, Tests/ContractChecks/test_games_live_rows_1226.py.
The owner decided: no background-music switch and no music or narration that starts by itself. Nothing in Release starts any now; what is left is unused code. Remove `PlayBackgroundMusic`, `PlayBackgroundMusicLifetime`, `PlayThemeMusicKey`, the `bgmEnabled` bindings and the unreachable sample music sheet in L19Sheets, with their stored keys, texts, project entries and catalogue rows if nothing else uses them. Media the player starts (chapter recording, video, voice clue) keeps working exactly as before, including its audio session: check who else used the duck or the session of the removed file, and keep that. Search with `git grep` for every removed name in App, Core, CheinUI, Tests and docs; list the result. Title of the pull request: "Remove the unused background music".

## 2 The play page: start, map, stops, arrival
Owns: L19LivePlay.swift, L19LivePlayParts.swift, L19LivePlayGate.swift, L19PlayEntry.swift, L19TurnNav.swift, App/PlayLiveStopHelp.swift, App/PlayHelpLadderPanel.swift, App/PlayLiveWalk.swift, their tests.
Compare with `pages/play/index.js`, `index.wxml`, `play-stage.wxml`, `play-topbar.wxml`, `play-help.wxml`, `play-overlays.wxml`: before the start (ticket, code, team, time window), the clock, order of stops, arrival by position, by code and by hand, refusals, skip, help and hints, coming back after the app was closed, the play changed by the author during a run.

## 3 Special games, part one: questions, choices, texts, photos
Owns: App/PlayKitQuestionForms.swift, PlayKitQuestoViews.swift, PlayKitDecisionProgressViews.swift, PlayKitReasoningForms.swift, PlayKitPersonalForms.swift, PlayKitNewGameForms.swift, PlayKitLegacyViews.swift, PlayKitAlbumView.swift, PlayPhotoModelConsent.swift, PlayAdvancedView.swift, PlayAdvancedTeamViews.swift, PlayAdvancedTurnBlock.swift, their tests.
Compare every kind of `pages/playkit` and `pages/play/poi-challenge` that is answered by a word, a choice, a form, a photo or a team turn: input rules and limits, number of tries, the wait after a mistake, partial results, what the player sees after right, wrong, refused and already done. Leave Core/PlayAdvancedRuntime.swift alone (just repaired, #1603).

## 4 Special games, part two: sensors, time, AR
Owns: App/PlayKitSensorChallengeView.swift, PlayKitTimedChallengeView.swift, PlayKitSpatialRevealView.swift, PlayKitSpatialAssets.swift, PlayKitGLBAssets.swift, PlayKitRealityModel.swift, PlayKitCameraPresentation.swift, PlayKitNativeSensorProvider.swift, RuntimePlayKitSensorProvider.swift, PlayKitG5KitSupport.swift, PlayKitScreen.swift, PlayKitMistakeCooldownViews.swift, App/NativeR2/Games/*.swift, their tests.
Compare every kind that uses compass, shake, holding still, sound level, countdown, reaction or the camera: thresholds and lengths, the way without the sensor or the permission, what happens on a call, in the background and after closing the app. AR is allowed to do more than the mini-program, never less. AR 显形 stays in 1.0.

## 5 The tools of a play
Owns: L19LiveTools.swift, App/PlayLiveTools.swift, App/PlayLiveStoryTools.swift, App/PlayLiveTeamTools.swift, App/PlayLiveTagTools.swift, App/PlayLiveExchangeTools.swift, App/PlayLiveShopStop.swift, App/PlayTeamBackpackView.swift, App/CastViews.swift, their tests.
Compare the tools menu and every page it opens with `pages/play` (theme-backpack, theme-plan-*, theme-player-ops*, cast-play, circle, merchant): is each row shown under the same conditions, does each action of a member, a leader and a helper exist, does a list renew after an action and when a teammate acts?

## 6 Chapters, choices and the end of a play
Owns: L19Chapter.swift, L19ChapterPage.swift, L19StoryFork.swift, L19StoryRules.swift, L19StoryRun.swift, L19FinishRecord.swift, L19SharePicture.swift, App/PlayLiveFinish.swift, App/CheinDataL19FinishLive.swift, App/PlayTeamFinishComposition.swift, their tests.
Compare with `pages/play/chapter-video.js`, `recap.js`, `finish-route-recommendation.js`, the finish parts of `index.wxml` and the reveal in `subpackagePass/reveal`: chapter order and locks, team votes on a choice, endings, rewards and badges, the summary, sharing, rating, what comes next. The share picture must contain no position.

## 7 Scored orienteering run and the Christmas hunt
Owns: App/OrientScore*.swift, Core/OrientScore*.swift, App/MPGap/Member/OrientScoreGapViews.swift, App/PlayLiveScoreTool.swift, App/OrientLobbyTeamsView.swift, App/TeamOrientBoardView.swift, L19Xmas*.swift, App/MPGap/XmasHunt/*.swift, App/PlayLiveXmasTools.swift, their tests.
Compare with `subpackageMember/orient-score` and with the Christmas hunt (search the mini-program for its page and data): points and penalties as shown, time limit, late finish, board, appeal and its answer; for Christmas the season's dates, tree order, card, claim and what remains readable after the season. JourneyXmas* files belong to another team.

## 8 Tests for the new code, and the frame of the city games
Owns: new files in CheinUI/Tests/L19GamesTests, Tests/AppUnitTests, Tests/CoreTests and Tests/ContractChecks only. Change no source file.
(a) The live play page grew by many parts on 12-25 and 12-26 with few tests. Write unit tests, most dangerous first: what `CheinDataL19GamesLive` reports for an accepted, refused, lost and repeated choice and arrival; rows of the tools menu per role and state; the finish page after a failed read; sign-out or another account during a run; every `L19GamesData` member passed on by `L19GamesUsage`. (b) The app's frame around the embedded city games (L19GameGuard, Keeper, Pause, Report, Shell, Maps): saved run after closing the app, another member's run never shown, leaving, a failed load, report. Test behaviour through real entry points, not source text, wherever the access level allows. A fault you find: failing test left out, the fault described with the line and a proposed repair under "Lines for the lead". Names and access levels must be read, not guessed: nothing is compiled here. `Pictures: none`.
