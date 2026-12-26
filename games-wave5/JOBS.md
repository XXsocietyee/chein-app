# Jobs of wave 5

Text review, where a job names it: from the code, in English and Chinese and at the largest text size. Look for strings with no English, English that is cut or overflows (fixed heights and widths, lineLimit(1), side by side rows that must stack), developer words, words that promise something the app does not do, buttons under 44 points. 1.0 sells no platform pass: 通行证 / pass must not appear in play, the word is 门票 / ticket.

## 1 A play whose ticket ran out, and the end of a play
Owns: L19LivePlayGate.swift, L19FinishRecord.swift, App/PlayLiveFinish.swift, a new file.
(a) Mini-program: after a free-explore ticket runs out (402) the player can still read the chapters they reached. In the app `PlayExperienceCoordinator` already loads them (`storyArchive`, `storyArchiveSource == .expired`) and PlayLiveFinish has a page for them; the need-pass card has no way to it. Add one secondary button, only when the archive is not empty. (b) On the finish page a failed read of the ending shows nothing: show one line and another try. (c) Text review of these pages.

## 2 What happens while walking
Owns: App/PlayJourneyContentViews.swift, App/MPGap/PlayRoam/PlayNavBubbleOverlay.swift, new files.
The mini-program's play page tells the player while the page is open that the next stop is near, shows the companion line, and shows the route's eggs. The app has these (`JourneyAmbientCoordinator`, `PlayAmbientTracking`, `PlayAmbientView`, `PlayNavBubbleOverlay`) on the old page only. Bring them to play-session through one host view for the run (as `PlayLiveMusicHost` in App/PlayLiveStoryTools.swift). Only in the foreground, only with a location permission already given, never ask by itself, never record or send a position that is not sent today, stop on leaving. Haptic and one short line, no sound. If the server sends no eggs or no line, nothing appears. The lead adds the host and, if it is real, a row 到点提醒.

## 3 Chapters read aloud
Owns: L19Chapter.swift, L19ChapterPage.swift, L19Narration.swift, L19StoryFork.swift, new files.
Mini-program: a paragraph can carry its own `voice`; with 旁白 on, it is read as it comes into view (`PlayStoryNarrator` and `PlaySoundSettings.voiceOn` exist in the app and are used by the old chapter page only). Find out whether the chapter data play-session receives carries these voices. If yes: bring it to L19ChapterPage, following the switch, stopping on leaving, in the background and on a call, never over the chapter's own recording; the play's music goes down through the existing duck. If the data is not there, write that down and change nothing. Text review of the chapter and fork pages.

## 4 Scored orienteering run: appeals
Owns: App/OrientScore*.swift, Core/OrientScoreReview*.swift, App/PlayLiveScoreTool.swift, App/OrientLobbyTeamsView.swift, App/TeamOrientBoardView.swift, their tests.
(a) `OrientScoreReviewWriter.submit` may say 已提交 for an earlier appeal's text: check with a test, repair. (b) 申诉漏记任务 asks for a stop number that no page shows: let the player pick the stop by name from the run's stops. (c) Text review of these pages.

## 5 The play page and its stop sheet
Owns: L19LivePlay.swift, L19LivePlayParts.swift, L19StopSheet files if there are any, App/PlayLiveStopHelp.swift, App/PlayHelpLadderPanel.swift.
Compare with the approved HTML `proto/pages/gameplay/play-session.js` (states normal, leg, gate, story, free; sheets stop, hints, chapters) line by line: what does the HTML or the mini-program offer at a stop that the app has not (导航 in the player's map app, 扫码到达, hints, skip, report a problem)? 锁屏走过去 and AR 箭头 only if the app already has a finished function for them. Make what is missing work with existing functions; never a button without one. Text review of the page, the sheet and the help panel.

## 6 Special games at a stop
Owns: App/PlayAdvancedView.swift, App/NativeR2/Games/*.swift, App/PlayKit*.swift.
Text review of every kit a published play can open on play-session (photo, scan, question, branch, compass, shake, quiet hold, countdown, AR reveal). Also: every refusal, failed load, offline and busy state has one clear way on; no kit can hold the player.

## 7 The tools' pages
Owns: L19LiveTools.swift, App/PlayLiveTools.swift, App/PlayLiveTeamTools.swift, App/PlayLiveExchangeTools.swift, App/PlayLiveTagTools.swift, App/PlayLiveStoryTools.swift, App/PlayLiveShopStop.swift, App/MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift, App/CastViews.swift.
Text review of the tools sheet and every page it opens (run clock, journal, entry code, team, lead, teammates, cast, clues, casebook, rewards, backpack, tasks, team backpack, trade, plans, character, tags, records, board, contact, music switch). "New-life summary" for 新生活总结 reads oddly: find a plain English title. A row's title and its page's title must be the same words. Each page: empty, failed and offline state with a way back.

## 8 Christmas hunt and the frame of the city games
Owns: L19Game*.swift, L19LanguageNotice.swift, L19Xmas*.swift, App/MPGap/XmasHunt/*.swift, App/PlayLiveXmasTools.swift.
Text review of the Christmas hunt (tree book, card, claim, intro) and of the app's own frame around the city games (loading, leave question, reload card, report sheet, language notice, 本地试玩 label). The games' HTML is never changed. Compare the Christmas hunt with the mini-program for missing functions and wrong states after the season or without a claim code.
