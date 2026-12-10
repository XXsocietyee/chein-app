# Lane strings-play (cloud-1209)
Goal: every player-visible string in the play / kit / editor-template files below is in the catalog with zh-Hans + en, and formats use LocaleDisplay. Zero hard-coded Chinese left in these files per `tools/check_l10n.py`; zero `check_locale_format.py` failures in them.

Files you own (and only these, plus the catalog/pbxproj):
App/ChapterStoryView.swift, App/DesignSystem/CYChapterFlip.swift, App/DesignSystem/CYDSControls.swift, App/DesignSystem/CYDSDialogSheet.swift, App/DesignSystem/CYDSPhotoCard.swift, App/DesignSystem/CYDSPopups.swift, App/DesignSystem/CYThemeMotion.swift, App/NativeR2/Games/NativeGameHUD.swift, App/NativeR2/Games/NativeGameTimedKit.swift, App/PlayAreaPopupSurfaces.swift, App/PlayGameStageViews.swift, App/PlayHUD.swift, App/PlayKitAlbumView.swift, App/PlayKitNewGameForms.swift, App/PlayKitSensorChallengeView.swift, App/PlayPlayerAndCircleViews.swift, App/PlayPrefabRuntimeView.swift, App/PlayRewardBadgeViews.swift, App/PlayInPlayTools.swift, App/PublishingManagementViews.swift, App/PublishingModesViews.swift, App/TemplateAuthoringView.swift, App/TemplateGameplayPickerSheet.swift, App/TemplateMiniGameConfigurationView.swift

Method:
1. For each file, list every CJK literal (`check_l10n.py` logic). Decide: SwiftUI view literal → keep as key, add catalog entry with en; plain String → `String(localized:defaultValue:comment:)`.
2. Use the mini-program's wording as the Chinese source when the app's Chinese differs only by typo; never change meaning.
3. Write English per COMMON glossary/tone. Kit names: keep consistent with existing en keys for the same kit (search the catalog first).
4. Fix `joinzh`/`unit` locale-format hits in PlayKitAlbumView, PlayRewardBadgeViews, PlayInPlayTools with LocaleDisplay helpers (add a helper to Core/LocaleDisplay.swift only if none fits — list it under "Outside my files").
5. Gates before/after in the PR.
