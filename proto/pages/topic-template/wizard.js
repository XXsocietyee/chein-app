/* topic-template lane · guided creation — REVERTED (owner 12-12):
   "for 'Theme' and 'Gameplay' publishing, do not use the new page designs you've created; stick to the layouts used in the
   mini-program. The same applies to the 'Gameplay Templates'."
   The 5-step 发布主题 wizard and 4-step 发布玩法模板 wizard that used to replace `publish-topic` / `publish-template` here
   are gone, together with their helper ids `publish-topic-editor` / `publish-template-intro`. The pages are now the
   mini-program ports registered in publish-topic.js (pages/publish/fabu) and publish-template.js
   (pages/publish/template-intro + pages/publish/temp). Previous code: git history of this file (commit 3fad9c196 and later).
   This file is kept empty only because manifest.js still lists it; it can be deleted once the manifest is rebuilt. */
