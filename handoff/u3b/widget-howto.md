# Add a widget (widget-howto): a short sheet from settings
Drawing: `widget-howto.html`. The in-app widget page (`widgets-gallery`) goes away: Apple asks not to copy widgets inside the app. **You continue the existing widgets-gallery
branches and draft PRs**: remove the gallery parts (phone previews, 主屏幕 / 锁定屏幕 / 待机), keep only the how-to as a sheet with id `widget-howto`.
- ✕ · 添加小组件. Three steps, each one line, one grey line and one small picture: 按住桌面空白处 (icons shake) · 点左上角「编辑」 再点「添加小组件」 · 搜索「城瘾」 选一个样子，点添加. Button 知道了.
- Entry: a row 添加小组件 in settings; ui-1 owns that page, so list it under Shared entries. Old links to `widgets-gallery` open settings with this sheet.
- Prototype: `P.pages['widgets-gallery']` keeps its id as a redirect. Native: system sheet, medium detent, scrolls at large text.
**Motion:** the small icons shake (still under Reduce Motion).
