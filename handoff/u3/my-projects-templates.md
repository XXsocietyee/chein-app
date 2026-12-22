# 我的项目 › 模板 (my-projects), and 我的模板 goes away
Owner, 12-22: 我的模板 moves into the 模板 tab of 我的项目, as in the mini-program. This page exists in the mini-program, so there is no drawing: the mini-program is the design.
Read first: `chengyinhub-xcx/subpackageA/pages/myproject/` (repo XXsocietyee/chengyin, master), its components, and the shots `proto/refs/B44-myproject-template.jpg` and, if present, `proto/refs/xcx/subpackageA-myproject__template.jpg`.
Old: `my-projects` in `proto/pages/topic-template/projects.js`, `my-templates` in `my-templates.js`, entries in `proto/pages/core/zzz-a1-roots-1219f.js:187`. Native: `L17MyProjects` (`L17Topics/Projects.swift`), `L17MyTemplates` (`L17Topics/MyTemplates.swift`), entries in `L01Frame/L01Template.swift`.
- The 模板 tab shows what the mini-program shows, in its order, cards and words. Colours follow the app's black, white and grey.
- Templates the player published, drafts, in review and rejected are there with the mini-program's own status words and actions.
- Imported games: rows in the same list with their review status, opening the old menu. Favourites: only if the mini-program's page has them. If it does not, leave them out and say where they could go; do not invent a place.
- Every link to `my-templates` opens `my-projects` on the 模板 tab; the id `my-templates` stays as a redirect, so old links work. In the prototype do this from your one new file; in native list the lines under "Shared entries".
**States:** all states of my-projects, including templates, tpl-loading, tpl-error, tpl-denied, empty.
File names: `proto/pages/zzzzzz-u3/my-projects-templates.js`, `U3MyProjectsTemplates*.swift`.
