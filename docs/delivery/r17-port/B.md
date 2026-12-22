STATUS: in progress

# r17-port-B

Base: `ef699b748` (`ui/batch-team-1222`). Lanes: L11, L09, L14, L13, L10, L12, and the backend contract R3A.

## Where a player really plays

```
QuestifyApp.appRoot → NativeSessionRoot → CheinAppRoot
  ├─ CheinUI pages → "play-session" (activityId / topicId: L13 ticket 开始游戏, L05 seats, L17 topic)
  │    → L19GamesRoot → L19LivePlay                                                    [A: run page]
  │         ├─ plain station (arrive / scan / answer)  → L19LiveStopSheet               [B: plain station]
  │         └─ kit station (advancedConfig, photo …)   → L19LiveKitSheet
  │              → L19GamesLive.l19StationPage → PlayLiveStationPage
  │              → PlayExperienceNodeView → PlayAdvancedView → PlayKitScreen / NativeGameKits*  [C: kit station]
  │    → L19LivePlayGate success / ended → L19FinishRecordView                          [D: finish page]
  └─ NativeSessionDestination → MPParityDestination(.screen "pages/play/index")
       → MPReviewedPageScreen → SessionPlayRuntimeView → PlayExperienceView
       → PlayExperienceNodeView (the same view as in C)                                 [E: old run page]
```

So `PlayExperienceView` (E) is only reached from links and secondary pages, but `PlayExperienceNodeView`,
`PlayAdvancedView`, `PlayKit*` and `NativeGameKits*` are also reached from the L19 run through
`PlayLiveStationPage` (C). A change in those shows in both. A change in `PlayExperienceView` itself does not reach A–D.

## Items

| Item | What the player gets | Mounted screen | Plan |
|---|---|---|---|
| L11 slots | Accusation asks who + how + why; submits `SUBMIT_ACCUSATION` | C `NativeGameAccusationKit` | port |
| L11 closeHint | 「很接近了：N 处或更少错误」 | C sort / match / classify / hangman / accusation | port |
| L11 remember | 「X会记住这件事」 after a branch choice | C `ChoiceKits` | port |
| L09 answer cost | Cost line before answering, server cooldown, tries used up | B and C | port; B is moved |
| L09 price before 看答案 | Confirmation names the price and the 0 score | C hint panel; B gets an entry to it | port; B is moved |
| L14 | 卷宗 / 证言 / 街道序列 | C `PlayAdvancedView` sheet | port |
| L13 | Reactive lines with a speaker | B (arrive, idle, wrong answer), D (run end), E (companion) | port; B and D are moved |
| L10 | Walking lines while the run page is open | A | moved onto the launch line's existing `PlayCorridorCueOverlay` |
| L12 | Route rating, record grid, endings, end countdown | D, A | moved |
| R3A | Scoring version, accusation cap, reactive effects | server fields read by the above | checked per item |
