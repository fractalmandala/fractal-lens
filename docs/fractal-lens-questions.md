**Product Scope**
1. Is this app for personal/local use only, or should it eventually support multi-device sync?
A. currently for personal and local use. eventually intend for a mobile companion, and a public open source view github repo.
2. Should the app be sandboxed for Mac App Store distribution, or distributed outside the Mac App Store?
A. distributed outside mac app store also.
3. Is Chrome Web Store publication required for v1, or can the extension be side-loaded during early versions?
A. extension can be side-loaded.
4. What is the app name: “Bookmarker” final, or placeholder?
A. App name is “Fractal Lens”
5. Should v1 include all listed features, or do you want an MVP cut?
A. we can have an MVP cut.

**Permissions & Browser Import**
6. How should the app request access to browser profile folders: macOS file picker, Full Disk Access instructions, or both?
A. Both
7. What should happen if browser SQLite files are locked while the browser is running?
A. if/when app open - show error dialog and method to fix error.
8. Should the app copy browser DB files to a temp location before reading them?
A. yes. copy  History, Bookmarks, and related DB files to a temp folder before reading.
9. Should imports include incognito/private history if any browser stores it, or ignore it?
A. ignore incognito and private history.
10. Should deleted browser bookmarks/history be removed from the app on future syncs, or does the app keep imported links forever?
A. on browser-source deletion - removed from the app; on user deletion inside app - tombstone URL so it does not reappear.
11. Should bookmark folder structure from browsers be imported?
A. no.
12. If yes, should browser folders become groups, tags, or just metadata?
A. see previous answer.
13. Should imported bookmarks and imported history be visually distinguishable?
A. no - bookmarks go into the groups. history remains in history.
14. Should users be able to disable history import and import bookmarks only?
A. yes.
15. Should users be able to disable specific profiles per browser?
A. no.
16. Should the app store source profile names, not just source browser names?
A. no.
17. What should happen if a browser/profile disappears after it was previously imported?
A. dont’t store per profile anyway.

**URL Identity & Deduplication**
18. Is deduplication based on exact URL string, normalized URL, or canonical URL?
A. store original URL, dedupe by normalized URL. Do not fetch canonical URL or follow redirects for dedupe in v1.
19. Should query parameters be preserved for identity?
A. yes
20. Should tracking params like `utm_*`, `fbclid`, `gclid` be stripped?
A. yes
21. Should URL fragments `#section` count as separate links?
A. no.
22. Should `http://` and `https://` versions merge?
A. yes.
23. Should trailing slashes merge?
A. yes.
24. Should redirects be resolved before deduping?
A. no.
25. Should YouTube URLs normalize across `youtube.com/watch?v=`, `youtu.be/`, Shorts, playlists, etc.?
A. yes.

**Metadata**
26. Where does `description` come from during browser import, since browser history usually does not store descriptions?
A. meta data description in <head> tags.
27. Should the app fetch page metadata automatically after import?
A. yes.
28. If yes, when: during import, lazily on display, or only on edit/export?
A. on import.
29. Should fetched metadata update existing imported titles/descriptions?
A. Yes, unless it has been manually edited by the user - then that persists.
30. Should favicon URLs be stored separately from thumbnails?
A. no.
31. Should failed metadata fetches be retried?
A. on user trigger.
32. Should the user be able to unlock a user-edited field so future imports can overwrite it?
A. no.
33. Is edit locking per field or only the single `isUserEdited` boolean shown in the data model?
A. keep per-field flags.

**Groups & Classification**
34. Are whitelist/blacklist entries simple substring matches, glob patterns, regexes, or typed rules?
A. substring matches + typed rules.
35. Should matching be case-insensitive?
A. no.
36. Should keyword matching tokenize words, or does substring matching count? Example: should `ai` match `mail`, `domain`, `chair`?
A. tokenize words. `ai` should not match `mail`, `domain`, etc.
37. Should domain matching understand registrable domains and subdomains?
A. yes.
38. Should a user be able to choose whether a rule applies to URL, title, description, or all fields?
A. yes.
39. Are group rules AND or OR within whitelist entries?
A. whitelist entries are OR by default; blacklist entries are OR and override whitelist.
40. Can a group have no whitelist and only manual assignments?
A. yes.
41. If a user manually adds a link to a smart group, can reclassification later remove it?
A. no. use a stored state for app `link_groups.assignmentType = rule | manualInclude | manualExclude`
42. If a user manually removes a link from a smart group, can reclassification later re-add it?
A. no. use a stored state for app `link_groups.assignmentType = rule | manualInclude | manualExclude`
43. Do manual group assignments need separate “locked include/exclude” state?
A. no. use a stored state for app `link_groups.assignmentType = rule | manualInclude | manualExclude`
44. Can Starred and Other be renamed or deleted, despite built-in groups being editable?
A. No.
45. If Other is deleted, what happens to uncategorized links?
A. It is not deletable.
46. If Starred is deleted, what happens to starred state?
A. it is not deletable.
47. Should built-in groups be restorable after deletion?
A. no.
48. Should group colors have defaults?
A. yes.
49. What are the default colors for built-in groups?
AI - #7048e8
Design and Webdev - #4263eb
Svelte - #fd7e14
Youtube - #f03e3e
Github - #ae3ec9
Google - #ff6b6b
Civitai - #15aabf
Starred - #8FBF28
Other - #f59f00

**Navigation & Tabs**
50. If there are many groups, should the top tab bar scroll, wrap, collapse, or become a dropdown?
A. scroll on x-axis overflow
51. What does Cmd+W do on a non-closable top-level tab like History?
A. nothing.
52. Can group tabs be closed from the tab bar, or only hidden by deleting/reordering groups?
A. do not allow closing permanent group tabs in v1; only delete/reorder groups.
53. Should the app remember the last selected tab on launch, or always History as currently specified?
A. remember.
54. In global search results, what happens if the same link appears in multiple groups?
A. show in all groups it appears in.

**Search**
55. Which fields are searchable: title, URL, description, group name, browser source, page content, bookmark folder?
A. title, url, description
56. Should search support fuzzy matching?
A. yes.
57. Should search support quoted phrases, boolean operators, or filters?
A. no.
58. Should global search include deleted links?
A. no.
59. Should search results update live as the user types?
A. yes
60. Should per-tab search text persist when switching tabs?
A. no.

**Sorting & Pagination**
61. Does “Most Recent” mean `lastVisitedAt`, bookmark added date, app `updatedAt`, or latest source timestamp?
A. `lastVisitedAt`.
62. For bookmarks with no history timestamp, what date is used?
A. date added.
63. Does “Most Visited” use summed browser visit count across all sources?
A. yes.
64. Should pagination apply to grid view too, or only History list mode?
A. both.
65. Should infinite scroll be used instead of pagination?
A. History: pagination; Time View: pagination or lazy section loading; Group views: infinite scroll.
66. Should Time View sections each paginate independently?
A. no independent pagination for v1; use lazy loading/infinite reveal inside each section.

**Opening Links & Browser Routing**
67. How should the app detect installed browsers and their bundle IDs?
A. automatically? And only take from Brave, Chrome, and Helium browsers.
68. What happens if a group’s preferred browser has been uninstalled?
A. when conflict exists, show browser picker/dropdown; default selection Chrome.
69. If a link belongs to multiple groups with different preferred browsers, which browser wins?
A. when conflict exists, show browser picker/dropdown; default selection Chrome.
70. Should the user choose the browser at open time in that conflict case?
A. when conflict exists, show browser picker/dropdown; default selection Chrome.
71. When opening from History or Time View, which group’s routing applies?
A. History
72. Should “Open in browser” have a dropdown to override routing temporarily?
A. yes.

**Add/Edit Link**
73. When manually adding a link, should the app fetch title/description/thumbnail automatically?
A. yes
74. Is URL required? Are title and description optional?
A. URL is required. rest are optional.
75. Should invalid URLs be rejected or normalized?
A. Rejected, with message toast giving instructions for how to fix.
76. If the user manually adds an existing URL, should the modal edit the existing link or show a duplicate warning?
A. Show duplicate warning.
77. What exactly does “Undo” inside a modal undo: last keystroke, last field blur, or last saved value?
A. last saved value.
78. Should edits autosave or only save on button press?
A. only on button press.
79. Should the thumbnail field accept a URL, local file, or both?
A. both.

**Delete & Undo**
80. Does deleting a link mean soft delete in DB or hard delete plus tombstone URL?
A. see answer to Q10.
81. Can users view or restore permanently deleted links later?
A. no.
82. Can users clear the deletion tracking/tombstone list?
A. yes.
83. If a deleted link is manually added again, does that remove it from deletion tracking?
A. yes.
84. If a group is deleted and then undo expires, are its rules permanently gone?
A. yes.
85. Should deleting a built-in group require stronger confirmation?
A. yes.

**Markdown Export**
86. Should Markdown export require network permission confirmation?
A. no extra confirmation per export; mention in onboarding/settings that exports fetch page content from the web.
87. Should export use current browser cookies/session, or unauthenticated HTTP only?
A. unauthenticated.
88. How should authenticated pages, paywalled pages, Google Docs, GitHub private repos, etc. behave?
A. unauthenticated HTTP export by default. If fetch fails or returns login/paywall content, export frontmatter plus a clear note. Do not try to use browser cookies in v1.
89. Should the app follow redirects during export?
A. yes.
90. Should exported filenames be sanitized, and what naming scheme should be used for duplicate filenames?
A. yes. slug, lowercase, trim and hyphenate the page’s title. for example if page title is `The Many Faces of the Hero` filename should be `the-many-faces-of-the-hero.md`
91. Should Markdown export include images downloaded locally, or leave remote image URLs?
A. have option for with or without images download. without images is the default.
92. Should export include the original HTML as fallback?
A. no.
93. Should users be able to bulk-export multiple links?
A. yes.
94. Should the frontmatter format be YAML strictly, and how should special characters be escaped?
A. yes YAML. use a YAML encoder rather than manual string building. Quote strings when needed, escape newlines/special characters, and serialize arrays normally.

**Thumbnails & Network**
95. Should thumbnail/favicons be fetched from the live web, browser cache, or both?
A. live.
96. Should network fetching be disabled by a privacy setting?
A. no.
97. Should there be a cache size limit?
A. no.
98. Should users be able to clear thumbnail/cache data?
A. no.
99. Should cached thumbnails be included in normal app backup? The spec says yes for archives, but should they survive normal app resets?
A. yes.
100. Should failed thumbnail fetches be permanently marked failed or retried later?
A. retried later.

**Backup & Restore**
101. What is the exact `.fractallensarchive` package structure?
A. 
manifest.json should include app version, archive version, created timestamp, and database schema version.
```
Fractal Lens Backup.fractallensarchive/
  manifest.json
  database.sqlite
  thumbnails/
  settings.json
  themes.json
```
102. Should archives be compressed?
A. no.
103. Should archives be encrypted or password protected?
A. no.
104. During merge restore, should groups/settings also merge, or only links?
A. groups/settings also.
105. How are group conflicts resolved during archive merge?
A. use settings of restore to over-ride.
106. How are user-edited fields resolved during archive merge?
A. use settings of archive to over-ride.
107. Should deleted-link tombstones be included in archives?
A. no.
108. Should restore require app restart?
A. yes.

**Settings**
109. What belongs in Preferences/Settings besides theme and import/export?
A. a Theme Editing view. detailed below at end here.
110. Should users configure included browsers/profiles after onboarding?
A. no.
111. Should users configure default save directory for Markdown exports?
A. yes.
112. Should users configure default preferred browser globally?
A. no.
113. Should users configure cache clearing, deletion tracking, and privacy/network behavior?
A. no.
114. Should app settings live entirely in UserDefaults, or partly in SQLite?
A. userdefaults. backup must serialize UserDefaults into settings.json

**Chrome Extension**
115. What is the extension name and branding?
A. `Fractal Lens Browser Extension`
116. Manifest V3, presumably, but should the spec state it explicitly?
A. sure.
117. What permissions should the extension request?
A. contextMenu, activeTab, storage, scripting, host permissions if metadata extraction requires them.
118. How does the extension know the user’s groups for the dropdown?
A. have a dialog open up and ask user to select group from a dropdown.
119. If the extension only uses URL scheme, how can it fetch current group list from the app?
A. Extension uses in-extension scheme of groups which are currently the current group list we have in specs. And extension has setting for user to add group there. So extension maintains its own list.
120. Should the app expose a local HTTP server/native messaging host for richer extension communication?
A. URL scheme only.
121. How is “last used group” stored: extension storage, app DB, or both?
A. both.
122. If group names change in the app, how does the extension update its dropdown?
A. extension’s list is separate and internal to it. If selected group in extension does not appear/match with a app group, save defaults to “Others” group.
123. Should quick-add be possible when the app is not running?
A. extension opens fractallens://add?...&quick=true; macOS launches app; app adds silently.
124. Should quick-add support selecting Starred?
A. yes.
125. Should extension-added links be marked with a source like `extension`?
A. no.
126. What notification system should show “Link added”: browser notification, macOS app notification, or in-app snackbar?
A. in-app snackbar/toast.

**macOS App Behavior**
127. Should the app have a menu bar extra/status item?
A. yes.
128. Should closing the window quit the app or keep it running?
A. closing main window hides it if menu bar extra is enabled; Cmd+Q quits.
129. Should the app support multiple windows?
A. no.
130. Should the app support drag-and-drop URLs into the window?
A. yes.
131. Should the app support Share Sheet integration?
A. no.
132. Should the app support Spotlight indexing?
A. yes.
133. Should the app support native macOS notifications?
A. no need.
134. Should the app be signed/notarized?
A. signed and notarized DMG for release.
135. What is the bundle identifier?
A. in.fractalmandala.fractallens

**Data Model & Persistence**
136. What are the actual SQLite tables and relationships?
A. spec should define at least:
```
links
groups
link_groups
deleted_urls
browser_sources
themes
sync_runs
app_settings if not all settings stay in UserDefaults
```
137. Should source browser/profile occurrences be stored as separate rows from the canonical link?
A. no.
138. Should visit history be stored as individual visits or only aggregate `firstVisitedAt`, `lastVisitedAt`, `visitCount`?
A. use this data model:
```
Store canonical links in `links`.

Store individual imported visits in `link_visits`, or at minimum store period buckets in `link_visit_periods`.

Use `links.firstVisitedAt`, `links.lastVisitedAt`, and `links.visitCount` as cached aggregate fields for sorting/performance.

Store group membership in `link_groups` with:
- linkId
- groupId
- assignmentType: rule | manualInclude | manualExclude
```
139. Time View requires history grouping. Should it show one row per unique link or repeated visits?
A. one row per unique link.
140. If a link was visited Today and last year, does it only appear under Today because of latest visit, or in every period where it had visits?
A. use this data model
```
Store canonical links in `links`.

Store individual imported visits in `link_visits`, or at minimum store period buckets in `link_visit_periods`.

Use `links.firstVisitedAt`, `links.lastVisitedAt`, and `links.visitCount` as cached aggregate fields for sorting/performance.

Store group membership in `link_groups` with:
- linkId
- groupId
- assignmentType: rule | manualInclude | manualExclude
```
141. Should bookmarks have bookmark-created timestamps separate from visit timestamps?
A. no.
142. Should groups be many-to-many with metadata like manual vs rule-based assignment?
A. need metadata, for preserving manual add/remove choices. `link_groups.assignmentType = rule | manualInclude | manualExclude`.
143. Should database migrations be planned from v1?
A. yes
144. Should the DB be recoverable if corrupted?
A. no.

**Performance**
145. What dataset size should v1 handle: 10k, 100k, 1M history rows?
A. 100,000 rows.
146. What is the acceptable first import time?
A. for 100k rows: target under 2 minutes, with progress visible and cancellation available.
147. Should import be cancellable?
A. yes
148. Should sync show detailed progress per browser/profile?
A. per browser yes.
149. Should reclassification be cancellable?
A. yes
150. Should large imports happen in batches with partial results visible?
A. yes

**Accessibility & Localization**
151. Is the app English-only?
A. yes.
152. Should all controls be VoiceOver accessible?
A. basic accessibility labels.
153. Are there keyboard navigation requirements beyond shortcuts?
A. no
154. Should Dynamic Type / larger text be supported?
A. yes.
155. Should high contrast mode be supported?
A. no.

**Design Assets**
156. What is the app icon/logo?
A. i will design and share.
157. Is Google Sans allowed/licensed for bundling in a native macOS app, or should the app use a system font fallback?
A. it is allowed. I can share all required ttf, woff, woff2 etc. files.
158. What are the exact dark and light theme palettes beyond the one theme color?
A. shared at bottom here.
159. What should empty states look like for History, Groups, Time View, Search, and failed import?
A. empty states should be empty.
160. What should loading/error states look like?
A. 
```
loading: inline spinner + short status text
import progress: modal/progress overlay with browser name
metadata failure: non-blocking badge/toast
export failure: Save still succeeds with frontmatter-only fallback
browser DB locked: dialog with “Quit browser and retry” guidance
```

**Testing & Release**
161. What browsers and versions must be tested?
A. Chrome.
162. What macOS versions beyond 14+ must be tested?
A. macOS 26+ only.
163. Are automated tests required for import/parsing/classification?
A. no.
164. Should there be sample browser DB fixtures?
A. no
165. What is the release target: local dev build, signed DMG, notarized app, Mac App Store, or TestFlight-style distribution?
A. DMG

## Theme Editing View
- a feature for user to edit the entire theme of the app. 
- all the above tokens should be live editable view hex code field + color picker spectrum
- spectrum features live drag where color changes live as user drags it
- any current config should be saveable as a theme with user-defined name of the theme and a type either "dark" or "light".
- tokens for default app dark and light themes are given below.
- button for opening this view should be in the globals in sidebar. clicking button opens the theme editor view in a right sidebar. width of this sidebar draggable from the partition line between main area and right sidebar.

## theme tokens

### dark theme

#### surface backgrounds
primary - main app background - #121212
alternate - large surfaces like sidebar - #151515
tertiary - surfaces like cards - #0F100F
backup - other surfaces, field backgrounds (like input background), etc. - #111111

#### surface borders
primary border - #2A2A2A
alternate border - use for border to surfaces/windows/tabs open in forefront like modals and dialogs for example - #484848

#### buttons
primary button
	- background - #1E7509
	- border - #1E7509
	- text
		- size - 14px
		- weight - 400
		- letter-spacing - 0
		- color - #FFFFFF
	- hover state
		- background - #2AA00D
		- hover border - #2AA00D
alternate button 
	- background - #323232
	- border - #323232
	- text
		- color - #DBDBDB
	- hover state
		- border - #1E7509
		- text color - #FFFFFF

#### text
colors
	- primary text - #FFFFFF
	- secondary text - #959595
	- tertiary text - #1E7509
sizes
	body text - 16px
	labels, pills - 13px
	headers - 20px
	buttons - 14px
line-heights
	body text: 1.4
	headers: 1.1
	labels, pills: 1.1
	buttons: 1.1
font-weight
	body text: 400
	headers: 600
	labels, pills, buttons: 400
letter-spacing: 0

### light theme

#### surface backgrounds
primary - main app background - #FDFDFC
alternate - large surfaces like sidebar - #F4F3EE
tertiary - surfaces like cards - #FFFFFF
backup - other surfaces, field backgrounds (like input background), etc. - #EDECE7

#### surface borders
primary border - #EAEAEA
alternate border - use for border to surfaces/windows/tabs open in forefront like modals and dialogs for example - #CFCFCF

#### buttons
primary button
	- background - #1E7509
	- border - #1E7509
	- text
		- size - 14px
		- weight - 400
		- letter-spacing - 0
		- color - #171616
	- hover state
		- background - #2AA00D
		- hover border - #2AA00D
alternate button 
	- background - #323232
	- border - #323232
	- text
		- color - #171616
	- hover state
		- border - #1E7509
		- text color - #171616

#### text
colors
	- primary text - #171616
	- secondary text - #6B6B6B
	- tertiary text - #1E7509
sizes
	body text - 16px
	labels, pills - 13px
	headers - 20px
	buttons - 14px
line-heights
	body text: 1.4
	headers: 1.1
	labels, pills: 1.1
	buttons: 1.1
font-weight
	body text: 400
	headers: 600
	labels, pills, buttons: 400
letter-spacing: 0