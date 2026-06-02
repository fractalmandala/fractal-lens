# Fractal Lens app specification

Fractal Lens is a native macOS app that imports, organizes, searches, opens, and exports bookmarks and browser history from Chromium-based browsers. It is local-first and stores data on the user's Mac in SQLite via GRDB.swift.

## Product scope

- **App name:** Fractal Lens.
- **Bundle identifier:** `in.fractalmandala.fractallens`.
- **Primary use:** personal, local desktop use.
- **Future direction:** mobile companion app and public open-source GitHub repository.
- **Distribution:** For personal v1: local build only. Defer signed/notarized DMG until external distribution.
- **Chrome extension:** side-loadable for v1; Chrome Web Store publication is not required for the first version.
- **MVP allowed:** v1 may ship with a focused subset, but the architecture must not block the features in this spec.

## Platform and architecture

- **Platform:** native macOS app.
- **Minimum macOS target:** macOS 26 Tahoe+.
- **Framework:** SwiftUI with AppKit where needed.
- **Local storage:** SQLite.
- **DB library:** GRDB.swift.
- **External web runtime:** none. Do not use Electron, Tauri, or an embedded web app shell.
- **Network behavior:** network fetches are allowed for metadata, thumbnails, and Markdown export. No per-export network confirmation is required, but onboarding/settings must mention that export and metadata features fetch live page data.
- **Release target:** local build runs on the owner’s macOS 26.3.1 machine; Chrome import validates against real browser data.
- **App signing/notarization:** required for release so Gatekeeper accepts the app cleanly.

## Key features

- Import bookmarks and history from Google Chrome, Brave Browser, and Helium.
- Import from all browser profiles found, but do not expose profile-level configuration or store profile names.
- Copy browser data files to a temporary app-controlled location before reading.
- Auto-classify links into editable smart groups.
- Allow links to belong to multiple groups.
- Preserve manual group include/exclude decisions during reclassification.
- Deduplicate links globally by normalized URL.
- Star any link to add it to the special Starred group.
- Provide History, Time View, and group navigation through the left sidebar.
- Search the current sidebar view and globally.
- Support grid and list display modes.
- Export full page content as Markdown per link.
- Route links to preferred browsers per group.
- Provide dark/light themes and a theme editor.
- Support backup/restore through `.fractallensarchive` packages.
- Provide a Chromium extension that can send pages to the app through `fractallens://` URLs.

## Browser data import

### Sources

- Google Chrome.
- Brave Browser.
- Helium Browser: <https://helium.computer/>.

### Browser data locations

- Chrome: `~/Library/Application Support/Google/Chrome/`.
- Brave: `~/Library/Application Support/BraveSoftware/Brave-Browser/`.
- Helium: `~/Library/Application Support/net.imput.helium/`.

### Permissions

- The app must support both:
  - macOS app-or-folder picker flow for granting access to browser apps or profile folders.
  - selecting `Chrome.app`, `Brave Browser.app`, or `Helium.app` should resolve to that browser's default Application Support profile root.
  - selecting a folder should use that folder directly as the profile root.
  - clear Full Disk Access instructions when required.
- If a browser SQLite database cannot be read because it is locked or inaccessible, show a dialog explaining the issue and how to fix it. Include guidance such as quitting the browser and retrying.

### Import method

- Copy `History`, `Bookmarks`, and related browser database files from each browser/profile into a temporary folder before reading.
- Read the copied files, not the live browser files.
- Ignore incognito/private history.
- Import full stored browser history, with no time cutoff.
- Import bookmarks.
- Do not import browser bookmark folder structure.
- Users can disable history import and import bookmarks only.
- Users cannot disable specific profiles per browser in v1.
- Do not store source profile names.
- Store source browser names.

### Import behavior

- On first launch, do not start browser sync automatically.
- On first launch, show Chrome, Brave, and Helium as selectable checkboxes.
- Pre-check detected browsers by default and leave unavailable browsers visible but not selected.
- The user may select multiple browsers.
- Sync starts only after the user clicks **Start Sync**.
- After onboarding, manual **Sync** / **Start Sync** triggers a rescan at any time using the currently selected browsers.
- No periodic background polling.
- Sync progress is shown per browser and per phase.
- Sync should import up to 100,000 total records across all selected browsers per run.
- Large imports run in batches, can be cancelled, and should show partial results as they become available.
- Target performance: 100,000 rows imported in under 2 minutes, with visible progress and cancellation.

### Sync progress UI

- During sync, show a live progress bar for the active browser import phase.
- Progress percentage is calculated from `processedRecords / totalRecords` for that browser/profile scan where the total is known.
- During classification, show a live progress bar calculated from `classifiedLinks / totalLinks`.
- Progress text should include both count and total, for example: `Imported 50,000 of 100,000 Chrome records`.
- The progress bar must update before metadata enrichment or classification can block the UI.
- Browser Sync panel is closeable/openable. It has a close button and toggles with Cmd+B.
- Browser Sync panel height is draggable from its bottom partition.
- Show a bottom console/log panel during sync.
- The console panel is closeable/openable. It has a close button at top-right and toggles with Cmd+J.
- Console panel height is draggable from its top partition.
- The console records timestamped update history such as:
  - `Imported Chrome history`
  - `Classifying Chrome history...`
  - `Classified Chrome history`
  - `Imported Brave history`
  - `Classifying Brave history...`
- Console entries should append in order and remain visible until the user clears them or a new sync starts.

### Browser-source deletion vs app deletion

- If a browser-source bookmark/history entry disappears on a future sync, remove that browser-source occurrence from Fractal Lens.
- If a canonical link no longer has any source occurrences and was not manually added by the user, remove it from the app.
- If a user deletes a link inside Fractal Lens, hard-delete the link and add its normalized URL to `deleted_urls` as a tombstone.
- Tombstoned URLs must not reappear from future imports.
- Users can clear the deletion/tombstone list.
- If a user manually adds a deleted URL again, remove that URL from tombstones.
- Permanently deleted links cannot be viewed or restored after the undo banner expires.

## URL identity and deduplication

### Canonical storage

- Store the original URL as imported or entered.
- Compute and store a normalized URL for deduplication.
- The normalized URL is the unique identity for a canonical link.
- Do not fetch canonical URLs from page HTML for dedupe in v1.
- Do not follow redirects for dedupe in v1.

### Normalization rules

- Preserve ordinary query parameters because they can identify distinct content.
- Strip tracking parameters including `utm_*`, `fbclid`, and `gclid`.
- Ignore URL fragments such as `#section` for identity.
- Merge `http://` and `https://` variants.
- Merge trailing slash variants.
- Normalize YouTube URLs across `youtube.com/watch?v=`, `youtu.be/`, Shorts, and playlist forms where they represent the same content.
- Normalize Google Drive file URLs by file ID. Variants such as `/file/d/{id}/view`, `/file/u/0/d/{id}/view`, `drive.google.com/accounts/SetOSID?...continue=...`, and `accounts.google.com/ServiceLogin?...continue=...` that point to the same Drive file must dedupe to one canonical link.

### Merge behavior

- Same normalized URL = same link, regardless of source browser.
- Merge source browsers.
- Merge visit data.
- Merge groups.
- For imported title/description conflicts, most recent source timestamp wins unless the field has been manually edited.
- Run a maintenance dedupe pass on app startup and after sync. This pass recomputes current canonical URLs for existing rows, merges rows that now resolve to the same canonical URL, preserves visits/source browsers/group memberships, prefers manual group overrides over rule assignments, and deletes the duplicate rows.

## Metadata fetching

- During import and manual Add Link/Edit Link saves, fetch live page metadata where possible.
- Description comes from page metadata, primarily `<meta name="description">` or equivalent Open Graph/Twitter metadata.
- Fetched metadata can update title, description, and thumbnail unless the corresponding field is user-edited.
- Failed metadata fetches are retried only on user trigger.
- Thumbnail/favicons are represented by the same thumbnail field in v1; do not model favicon as a separate user-visible asset.
- Manual add should fetch title, description, and thumbnail automatically after a valid URL is entered and saved.

## Groups and classification

### Group model

Default groups and user-created groups are smart groups, except for Starred and Other.

All normal groups can be:

- renamed;
- edited;
- reordered;
- assigned a color;
- assigned a preferred browser;
- deleted.

The special groups **Starred** and **Other**:

- cannot be renamed;
- cannot be deleted;
- cannot be rule-edited;
- are always present.

Built-in groups other than Starred and Other can be deleted. Deleted built-in groups are not automatically restorable in v1.

### Default groups

| Group | Default color | Default matching rules |
|---|---:|---|
| AI | `#7048e8` | Keywords: gpt, claude, llama, gemini, openai, anthropic, perplexity, huggingface, ai, agent, orchestration, model; but exclude all domains that are captured in AI Chat group |
| Design & Webdev | `#4263eb` | Keywords: css, tailwind, bootstrap, design, figma, ui, ux, component library, styling, responsive, webdev |
| Svelte | `#fd7e14` | Keywords: svelte, sveltekit |
| YouTube | `#f03e3e` | Domains: youtube.com, youtu.be |
| GitHub | `#ae3ec9` | Domain: github.com |
| Google | `#ff6b6b` | Domain: google.com, including subdomains such as mail.google.com and drive.google.com |
| Civitai | `#15aabf` | Domains: civitai.com, civitai.red |
| AI Chat | `#f06595` | Domains: https://chatgpt.com/, chat.openai.com, https://gemini.google.com/app, https://claude.ai/design, https://claude.ai/ |
| Twitter | `#74c0fc` | Domains: all Twitter/X links |
| Social | `#74c0fc` | Domains: all facebook.com, instagram.com, linkedin.com |
| Starred | `#7AA320` | Manual only |
| Other | `#f59f00` | Fallback only |

### Matching rules

- Groups use domain matching plus keyword/rule matching.
- Rules can be substring matches or typed rules.
- Each rule can target URL, title, description, or all fields.
- Domain rules must understand registrable domains and subdomains.
- Keyword matching tokenizes words. Example: `ai` must not match `mail`, `domain`, or `chair`.
- Matching is case-sensitive.
- Whitelist entries are OR by default.
- Blacklist entries are OR by default.
- Blacklist overrides whitelist.
- A group may have no whitelist and only manual assignments.

### Multiple group membership

- A link can belong to multiple groups simultaneously.
- If multiple group rules match, the link is added to all matching groups.
- There is no group priority for classification.
- Exception: if a link is classified into AI Chat by rules, rule-based classification must not also add it to other normal groups. Starred can still be added manually by the user.
- Other is fallback-only. A link appears in Other only if it belongs to zero non-Other groups.
- Starred is manual only. Star/unstar controls determine membership.

### Manual overrides

Reclassification must not undo manual user choices.

Store group membership metadata in `link_groups.assignmentType`:

- `rule`: membership created by current smart-group rules.
- `manualInclude`: user explicitly added link to group; reclassification must not remove it.
- `manualExclude`: user explicitly removed link from group; reclassification must not re-add it.

### Reclassification

- Run group rules on import.
- Run group rules when whitelist/blacklist/rule definitions change.
- Reclassification runs in the background.
- Show progress for large datasets.
- Reclassification is cancellable.
- Starred is excluded from reclassification.
- Other is recalculated after non-Other groups are updated.

## Browser routing

- Each normal group can have a preferred browser.
- Supported browsers for routing: Chrome, Brave, Helium.
- Browser installation and bundle IDs are detected automatically.
- If a group has no preferred browser, use the default behavior for the current context.
- If a preferred browser is missing or uninstalled, show a browser picker/dropdown and default the selection to Chrome.
- If a link belongs to multiple groups with conflicting preferred browsers, show a browser picker/dropdown and default the selection to Chrome.
- The Open button should support a dropdown to temporarily override routing.
- Opening from a specific group uses that group's routing.
- Opening from History or Time View uses the History/default route context and can expose the browser dropdown.

## UI

### Layout

- Clean, modern native macOS UI.
- Left sidebar + main panel layout, with optional right Theme Editor sidebar.
- The app shell should follow the `div#1440wMAIN` Figma reference from the `backups` design: 260px left sidebar, dense central browser/content panels, and 320px right Theme Editor sidebar.
- The left sidebar is one continuous background surface from top to bottom.
- Main area contains the Browser Sync panel, compact search/sort/view toolbar, and content area.
- There is no duplicate top tab bar in v1; the visible sidebar is the source of truth for History, Time View, and group navigation.
- Panel and content surfaces are visually distinct through dark surfaces and `#2A2A2A` borders.
- A right sidebar can open for Theme Editing.
- Default minimum window size: 900 x 600.
- Window size and position are remembered via UserDefaults.
- The app remembers the last selected sidebar view on launch.

### App lifecycle

- App has a menu bar extra/status item.
- Closing the main window hides it if the menu bar extra is enabled.
- Cmd+Q quits the app.
- Multiple windows are not supported.
- Drag-and-drop URLs into the window are supported.
- Share Sheet integration is not required.
- Spotlight indexing is supported.
- Native macOS notifications are not required.

### Typography and base styling

- Font family: Google Sans, with bundled font files supplied by the app owner.
- Letter spacing: 0.
- Basic accessibility labels are required for controls.
- Dynamic Type / larger text support is required.
- High contrast mode is not required.
- App is English-only.

### Views and navigation

The left sidebar navigation contains:

1. **History**: all imported/manual links, deduplicated, sorted by time descending.
2. **Time View**: history grouped by visit periods.
3. **Groups**: one navigation item per group, including Starred and Other.

If there are many groups, the sidebar scrolls vertically.

Permanent top-level views cannot be closed in v1. Groups can only be removed by deleting groups from the sidebar/modal flow.

Cmd+W:

- closes a modal if one is open;
- otherwise does nothing on permanent top-level views.

### History view

- Search field at top.
- View mode toggle in the main toolbar.
- Defaults to list view.
- List columns: title, URL, groups, last visited time.
- Grid uses the shared card design.
- Sorted by `lastVisitedAt` descending by default.
- For bookmarks without history, use date added as the date value.
- Pagination applies to list and grid.
- Page size: 100 items after the first 1000 inline/loaded items.

### Time View

- Separate top-level sidebar view, not a filter inside History.
- Groups history by:
  - Today's Links;
  - Yesterday's Links;
  - This Week, current calendar week Monday-Sunday;
  - This Month, current calendar month;
  - Links 2026, Links 2025, etc. by calendar year.
- Sections are collapsible.
- Each section shows one row/card per unique link for that period.
- If a link was visited in multiple periods, it appears in each relevant period.
- Backing data must come from `link_visits` or period buckets, not only aggregate fields.
- Defaults to list view.
- No independent pagination per section in v1. Use lazy loading/infinite reveal inside sections.

### Group view

- Search field at top.
- View mode toggle in the main toolbar.
- Defaults to grid view.
- Grid uses cards.
- List uses compact rows.
- Group views use infinite scroll rather than page controls.
- Sort dropdown: Most Recent, Oldest, Title A-Z, Title Z-A, Most Visited.
- Most Recent uses `lastVisitedAt`.
- Most Visited uses summed visit count across sources.
- Sort preference persists per group.
- Group-specific pinned links always appear at the top of that group view regardless of the selected sort option.
- Multiple pinned links in the same group sort alphabetically ascending by title.
- Pinning is group-specific. Pinning a link in one group does not pin it in other groups.

### Search

#### Current-view search

- The main toolbar has one search field.
- In current-tab scope, search applies only to the currently selected sidebar view.
- Searchable fields: title, URL, description.
- Supports fuzzy matching.
- Does not support quoted phrases, boolean operators, or advanced filters in v1.
- Results update live as the user types.
- Current-tab search text does not persist when switching sidebar views.

#### Global search

- Accessible via Cmd+Shift+F and the main search scope toggle.
- Searches title, URL, and description across all groups/history.
- Excludes deleted/tombstoned links.
- Results replace the current view content temporarily.
- Results are grouped by source, such as History or group name.
- If the same link appears in multiple groups, show it under all groups where it appears.
- Clicking a result navigates to or selects that link.
- Clear Search restores the previous view.

### View mode toggles

Every item view supports:

- grid view;
- list view.

Toggle locations:

- main toolbar, next to search/sort controls, affects current view only.

Preferences are stored in UserDefaults.

Defaults:

- History: list.
- Time View: list.
- Group views: grid.

### Link card

Grid card displays:

- thumbnail from live metadata/og:image, YouTube video ID-derived thumbnails, or group-specific bundled fallback thumbnails;
- title;
- description;
- group badges whose pill backgrounds use the group's default/current color;
- Pin to Top button in group views only;
- Download as Markdown button;
- Star/Unstar button;
- Edit button;
- Open in browser button/dropdown.
- Clicking anywhere on the card opens the Edit Link modal.
- Cmd-clicking anywhere on the card opens the link in the routed browser.

### List row

Compact row displays:

- small thumbnail/fallback image, 16 x 16;
- title;
- group badges;
- In History view only, omit group badges so each row remains a single-line item.
- last visited date;
- Pin to Top button in group views only;
- Open in browser;
- Star/Unstar;
- Download as Markdown;
- Edit.
- Clicking anywhere on the row opens the Edit Link modal.
- Cmd-clicking anywhere on the row opens the link in the routed browser.

### Sidebar

Sidebar contains:

- A top action row immediately below the app title with same-style buttons:
  - Add Group;
  - Add Link;
  - Theme Editor.
- History and Time View navigation rows.
- Group list with:
  - group name;
  - live link count;
  - edit button;
  - drag-to-reorder.

Sidebar group order determines group navigation order.

### Modals

#### Add/Edit Link modal

Triggers:

- Edit button on a link.
- Add Link button in the sidebar top action row.
- Cmd+N.
- `fractallens://add` URL scheme.
- URL drag/drop.

Fields:

- Link URL, required.
- Link title, optional.
- Link description, optional.
- Link thumbnail, optional; accepts remote URL or local file.
- Group assignment, multi-select.
- Starred toggle.

Behavior:

- Invalid URLs are rejected with a toast explaining how to fix the URL.
- Manually adding an existing URL shows a duplicate warning.
- Metadata fetch starts automatically for valid new URLs.
- Edits save only on Save.
- Undo reverts to the last saved value.
- Clicking outside the modal or pressing Escape closes the modal without saving unsaved changes.

Actions:

- Save.
- Undo.
- Cancel.
- Close.

#### Create/Edit Group modal

Triggers:

- Add Group in the sidebar top action row.
- Edit button on group in sidebar.

Fields:

- Group name.
- Group description.
- Group logic, informational.
- Whitelist rule entries, editable.
- Blacklist rule entries, editable.
- Rule target fields: URL, title, description, all fields. The UI must provide a way to enter group logic that drives auto-classification.
- Group color hex code.
- Preferred browser picker.

Actions:

- Save.
- Undo, reverting to last saved value.
- Cancel.
- Close.

### Delete confirmation and undo

- Deleting a link or group shows a standard macOS confirmation alert.
- Delete link message: `Delete this link? It will no longer appear in any group. Links deleted from the app won't re-appear on re-import.`
- Delete group message: `Delete this group? Links in this group will remain in other groups. Group rules will stop applying.`
- Buttons: Cancel, Delete.
- Deleting a built-in group requires stronger confirmation.
- After deletion, show a temporary bottom undo banner:
  - `Link deleted. [Undo]`
  - `Group deleted. [Undo]`
- Banner auto-dismisses after 5 seconds.
- Undo restores the deleted item immediately.
- If the banner expires:
  - link deletion is permanent and tombstoned;
  - group deletion is permanent and rules are gone.

### Onboarding

On first launch when no database exists:

- Show welcome screen with app logo and name.
- Description: `Import your bookmarks and history from Brave, Chrome, and Helium. Organize them into smart groups.`
- Mention that metadata, thumbnails, and Markdown export may fetch live page data from the web.
- Browser detection list: Brave, Chrome, Helium.
- Show Chrome, Brave, and Helium as selectable checkboxes.
- Pre-check detected browsers.
- Unavailable browsers remain visible but unchecked and labeled as not detected.
- User can select multiple browsers.
- Each browser row includes **Choose App or Folder...** for manually selecting the browser app bundle or Application Support profile root.
- Include option to disable history import and import bookmarks only.
- Include **Start Sync** button.
- **Start Sync** is disabled until at least one browser is selected or a browser source is chosen manually.
- Include Skip link. Skip lands on empty History view.

Import click flow:

1. User selects one or more browsers.
2. User clicks **Start Sync**.
3. Show per-browser import progress with count, total, percentage, and a progress bar.
4. Append import/classification events to the bottom console.
5. Run classification after import and show classification progress with count, total, percentage, and a progress bar.
6. On completion, transition to History.
7. Show snackbar: `Imported X links from Y browsers.`

Subsequent launches skip onboarding. They should not silently start a heavy browser sync before the user can see or change the selected browsers. The main sync screen should show browser checkboxes, current detection state, the Include history toggle, and **Start Sync**.

### Empty/loading/error states

- Empty states should be visually empty/minimal.
- Loading state: inline spinner plus short status text.
- Import progress: inline or modal progress surface with browser name, processed count, total count, percentage, progress bar, and console log.
- Metadata failure: non-blocking badge or toast.
- Export failure: save still succeeds with frontmatter-only fallback.
- Browser DB locked: dialog with `Quit browser and retry` guidance.

## Thumbnail fetching

- Fetch thumbnails from the live web.
- Lazy fetch on view: fetch `og:image` only when a link card/row is about to be displayed.
- Cache thumbnails locally on disk after first fetch.
- Prefer real YouTube video thumbnails by deriving thumbnails from YouTube video IDs when metadata does not provide one.
- No cache size limit in v1.
- Users cannot clear thumbnail/cache data in v1.
- Failed thumbnail fetches are retried later.
- Fallback: show a bundled group-specific thumbnail if `og:image` is unavailable or fetch fails.
- Fallback thumbnail mapping:
  - YouTube: `fractal-lens-thumbnail-youtube.png`
  - Starred: `fractal-lens-thumbnail-starred.png`
  - Google: `fractal-lens-thumbnail-google.png`
  - Design & Webdev: `fractal-lens-thumbnail-design-and-webdev.png`
  - AI: `fractal-lens-thumbnail-ai.png`
  - Svelte: `fractal-lens-thumbnail-svelte.png`
  - AI Chat: `fractal-lens-thumbnail-ai-chat.png`
  - Civitai: `fractal-lens-thumbnail-civitai.png`
  - Twitter: `fractal-lens-thumbnail-twitter.png`
  - GitHub: `fractal-lens-thumbnail-github.png`
  - Other: `fractal-lens-thumbnail-other.png`
  - Any uncovered group: `fractal-lens-thumbnail-default.png`
- Cached thumbnails are included in backup archives and should survive normal app resets where possible.

## Keyboard shortcuts

| Shortcut | Action |
|---|---|
| Cmd+F | Focus current view search field |
| Cmd+Shift+F | Focus global search |
| Cmd+N | Open Add Link modal |
| Cmd+, | Open Preferences/Settings |
| Cmd+W | Close modal if open; otherwise no-op on permanent top-level views |
| Cmd+B | Toggle Browser Sync panel |
| Cmd+J | Toggle bottom console |
| Escape | Close modal or dismiss overlay |
| Cmd+1-9 | Switch to sidebar navigation item by index, History=1, Time View=2, Groups=3+ |
| Cmd+Delete | Delete selected link with confirmation |
| Cmd+Shift+E | Export Fractal Lens archive |
| Cmd+Shift+I | Import Fractal Lens archive |

## Data model

### Required tables

The implementation should define at least:

- `links`
- `link_visits`
- `groups`
- `link_groups`
- `deleted_urls`
- `browser_sources`
- `themes`
- `sync_runs`

Most app preferences live in UserDefaults. Backup must serialize UserDefaults into `settings.json`. If any settings require relational querying or migration, they may be mirrored in `app_settings`.

Database migrations must be planned from v1.

Database corruption recovery is not required in v1.

### `links`

Canonical deduplicated links.

| Field | Type | Notes |
|---|---|---|
| id | UUID/String/Integer PK | Internal primary key |
| originalUrl | String | Original URL as imported or entered |
| normalizedUrl | String unique | Deduplication key |
| title | String | Link title |
| description | String? | Metadata description |
| thumbnail | String? | Remote URL or local file reference |
| isStarred | Bool | Mirrors Starred membership for fast reads |
| firstVisitedAt | Date? | Cached aggregate from visits |
| lastVisitedAt | Date? | Cached aggregate from visits/date added |
| visitCount | Int | Cached aggregate |
| sourceBrowsers | [String] | Can be modeled relationally via `browser_sources` |
| titleUserEdited | Bool | Field-level overwrite lock |
| descriptionUserEdited | Bool | Field-level overwrite lock |
| thumbnailUserEdited | Bool | Field-level overwrite lock |
| groupAssignmentUserEdited | Bool | Field-level marker for user group edits |
| manuallyAdded | Bool | True when created manually/extension, not only browser import |
| createdAt | Date | App insertion date |
| updatedAt | Date | App update date |

### `link_visits`

Individual imported visits, deduplicated as needed.

| Field | Type | Notes |
|---|---|---|
| id | UUID/String/Integer PK | Internal primary key |
| linkId | FK links.id | Canonical link |
| visitedAt | Date | Visit timestamp |
| sourceBrowser | String | Chrome, Brave, Helium |
| sourceKind | String | history, bookmark, manual, extension |
| sourceVisitId | String? | Optional browser-specific ID for dedupe |
| createdAt | Date | App insertion date |

Use `link_visits` to power Time View. `links.firstVisitedAt`, `links.lastVisitedAt`, and `links.visitCount` are cached aggregates for sorting/performance.

Bookmarks without history use date added as their visit/date value for sorting and display, but bookmarks do not require a separate bookmark-created timestamp field.

### `groups`

| Field | Type | Notes |
|---|---|---|
| id | UUID/String/Integer PK | Internal primary key |
| name | String | Display name |
| description | String? | User-facing description |
| logic | String? | Informational matching intent |
| whitelist | JSON/Text | Rule entries |
| blacklist | JSON/Text | Rule entries |
| color | String | Hex color |
| preferredBrowser | String? | Bundle ID or browser key |
| isBuiltIn | Bool | Default group marker |
| isSpecial | Bool | Starred/Other marker |
| sortOrder | Int | Sidebar/navigation order |
| createdAt | Date | |
| updatedAt | Date | |

### `link_groups`

Many-to-many membership table with override metadata.

| Field | Type | Notes |
|---|---|---|
| linkId | FK links.id | |
| groupId | FK groups.id | |
| assignmentType | String | `rule`, `manualInclude`, `manualExclude` |
| pinnedToTop | Bool | Group-specific pin state. Pinned links appear first in that group view. |
| createdAt | Date | |
| updatedAt | Date | |

Manual include/exclude rows must be preserved during reclassification.

### `deleted_urls`

| Field | Type | Notes |
|---|---|---|
| normalizedUrl | String unique | Tombstoned URL |
| originalUrl | String? | Original deleted URL if available |
| deletedAt | Date | |

### `browser_sources`

Tracks source-browser presence for canonical links without exposing profile names.

| Field | Type | Notes |
|---|---|---|
| linkId | FK links.id | |
| browser | String | Chrome, Brave, Helium |
| sourceKind | String | history/bookmark |
| firstSeenAt | Date | |
| lastSeenAt | Date | |

### `themes`

Stores user-created themes.

| Field | Type | Notes |
|---|---|---|
| id | UUID/String/Integer PK | |
| name | String | User-defined theme name |
| type | String | dark/light |
| tokens | JSON/Text | Full token set |
| createdAt | Date | |
| updatedAt | Date | |

### `sync_runs`

Tracks import/sync attempts.

| Field | Type | Notes |
|---|---|---|
| id | UUID/String/Integer PK | |
| startedAt | Date | |
| finishedAt | Date? | |
| status | String | running/succeeded/failed/cancelled |
| browser | String? | Browser being processed |
| importedCount | Int | |
| errorMessage | String? | |

### Edit priority on re-import

- Field-level user edit flags control overwrite behavior.
- If `titleUserEdited` is true, import/metadata fetch must not overwrite title.
- If `descriptionUserEdited` is true, import/metadata fetch must not overwrite description.
- If `thumbnailUserEdited` is true, import/metadata fetch must not overwrite thumbnail.
- Group assignment changes are preserved through `link_groups.assignmentType`.
- Users cannot unlock fields for future overwrite in v1.

## Markdown export

### User behavior

- Each link has a Download as Markdown action.
- Bulk Markdown export is not part of v1 product behavior and must not be reachable from cards, rows, search, menus, toolbar, or keyboard shortcuts.
- Export started, completed, and failed states show a toast. Errors include the error message.
- Default export does not download images.
- User can choose an option to download images.
- Standard macOS Save dialog is used for single-link export.
- Users can configure a default Markdown export directory.

### Library

- Use `html-to-markdown-swift` v0.9.0+.
- Use SwiftSoup for HTML parsing/content extraction.
- Use a YAML encoder for frontmatter. Do not manually concatenate YAML for production export.

### Export pipeline

1. User clicks Download as Markdown.
2. App fetches page HTML with unauthenticated HTTP request.
3. Follow redirects.
4. Set a User-Agent header to reduce bot blocking.
5. Timeout: 15 seconds.
6. If the fetched response is not useful HTML, fall back to frontmatter-only export with note.
7. Extract content with SwiftSoup:
   - prefer `<article>`;
   - else `<main>`;
   - else `<body>`.
8. Strip `<script>`, `<style>`, `<nav>`, and `<footer>`.
9. Convert to Markdown using:
   - `CommonmarkPlugin`;
   - `GFMPlugin`;
   - `TypographyPlugin`;
   - `YouTubeEmbedPlugin`.
10. Set domain/origin option for relative URL resolution.
11. Generate YAML frontmatter.
12. Save `.md` file.

### Authenticated/private content

- v1 export is unauthenticated.
- Do not try to use browser cookies/session in v1.
- Authenticated pages, private repos, Google Docs, paywalled pages, and similar pages may export login/paywall content or fail.
- If fetch fails or returns unusable content, export frontmatter plus a clear note.

### Filename rules

- Sanitize filenames.
- Use page title slug:
  - lowercase;
  - trim whitespace;
  - hyphenate words;
  - remove/replace invalid filesystem characters.
- Example: `The Many Faces of the Hero` -> `the-many-faces-of-the-hero.md`.
- If a file already exists, rely on NSSavePanel replacement/rename behavior for single export.

### Frontmatter

Use strict YAML generated by encoder:

```yaml
---
title: "{link title}"
url: "{link URL}"
description: "{link description}"
groups:
  - "{group name}"
source_browsers:
  - "{browser name}"
exported_at: "{ISO 8601 timestamp}"
---
```

Quote and escape special characters through the YAML encoder.

### Export errors

| Scenario | Behavior |
|---|---|
| Timeout, DNS, SSL, network failure | Save frontmatter plus `*[Page content could not be fetched at export time]*` |
| Non-HTML content such as PDF/image/binary | Save frontmatter plus note |
| Empty/malformed HTML | Save frontmatter plus note |
| Converter returns empty output | Fall back to raw body text extracted by SwiftSoup |
| Auth/paywall/login content | Save fetched visible content if meaningful; otherwise frontmatter plus note |

Fetched HTML pages are not cached between exports.

## Backup and restore

### Archive format

- Archive extension: `.fractallensarchive`.
- Archive is a macOS package/folder, not compressed.
- Archive is not encrypted or password protected in v1.
- Tombstones are not included in archives.
- Restore requires app restart.

Package structure:

```text
Fractal Lens Backup.fractallensarchive/
  manifest.json
  database.sqlite
  thumbnails/
  settings.json
  themes.json
```

`manifest.json` includes:

- app version;
- archive version;
- created timestamp;
- database schema version.

### Export archive

- Menu: File -> Export Fractal Lens Archive.
- Shortcut: Cmd+Shift+E.
- Standard macOS Save dialog chooses destination.
- Archive includes:
  - SQLite database snapshot;
  - cached thumbnails;
  - serialized UserDefaults settings in `settings.json`;
  - themes in `themes.json`.

### Import archive

- Menu: File -> Import Fractal Lens Archive.
- Shortcut: Cmd+Shift+I.
- Standard macOS Open dialog selects `.fractallensarchive`.
- If current database is empty, restore entirely.
- If current database has data, prompt: Replace or Merge.
- Replace deletes current DB and restores archive.
- Merge imports links/groups/settings/themes.
- During merge, archive settings override current settings.
- Group conflicts resolve by archive settings overriding current settings.
- User-edited field conflicts resolve by archive values overriding current values.
- Show progress indicator during import.
- Restart app after restore/import completion.

## Settings and theme editor

### Settings

Preferences/settings include:

- theme mode;
- saved themes;
- default Markdown export directory;
- archive import/export actions;
- clear deletion/tombstone list action.

Users can choose included browsers from the main sync screen by selecting Chrome, Brave, and/or Helium checkboxes.

Users can manually choose a browser app bundle or profile root from the main sync screen.

Users cannot configure a global preferred browser in v1.

Users cannot configure cache clearing or privacy/network behavior in v1.

Most settings live in UserDefaults and must be exported to `settings.json` during backup.

### Theme editor

- Opened from sidebar global controls.
- Opens as a right sidebar.
- Right sidebar target width is 320px in the default shell.
- User can live-edit all theme tokens.
- Each color token has a hex code field and color picker spectrum.
- Spectrum drag updates colors live.
- Font family tokens have a drop-down that uses local font book/library.
- Font size has 3 options - small, default, big.
- User can save current token configuration as a named theme.
- Saved theme type is either `dark` or `light`.

### Default dark theme tokens

#### Surface backgrounds

- Primary/main app background: `#121212`
- Alternate/large surfaces like sidebar: `#151515`
- Tertiary/cards: `#0F100F`
- Backup/fields/other surfaces: `#111111`
- Browser Sync panel background: `#0E0E0E`
- Console Log panel background: `#0E0E0E`

#### Surface borders

- Primary border: `#2A2A2A`
- Alternate border for foreground surfaces/modals/dialogs: `#484848`

#### Primary button

- Background: `#1E7509`
- Border: `#1E7509`
- Text color: `#FFFFFF`
- Text size: 14px
- Text weight: 400
- Letter spacing: 0
- Hover background: `#2AA00D`
- Hover border: `#2AA00D`

#### Alternate button

- Background: `#323232`
- Border: `#323232`
- Text color: `#DBDBDB`
- Hover border: `#1E7509`
- Hover text color: `#FFFFFF`

#### Text

- Primary text: `#FFFFFF`
- Secondary text: `#959595`
- Tertiary text: `#1E7509`
- Sizes in Default setting
	- Body size: 16px
	- Labels/pills size: 13px
	- Headers size: 20px
	- Buttons size: 14px
- Sizes in Small setting
	- Body size: 14px
	- Labels/pills size: 11px
	- Headers size: 17px
	- Buttons size: 12px
- Sizes in Big setting
	- Body size: 18px
	- Labels/pills size: 14px
	- Headers size: 24px
	- Buttons size: 16px
- Body line-height: 1.4
- Headers line-height: 1.1
- Labels/pills line-height: 1.1
- Buttons line-height: 1.1
- Body weight: 400
- Header weight: 600
- Labels/pills/buttons weight: 400
- Letter spacing: 0
- Default font family: 'Google Sans', sans-serif

### Default light theme tokens

#### Surface backgrounds

- Primary/main app background: `#FDFDFC`
- Alternate/large surfaces like sidebar: `#F4F3EE`
- Tertiary/cards: `#FFFFFF`
- Backup/fields/other surfaces: `#EDECE7`
- Browser Sync panel background: `#FAFAFA`
- Console Log panel background: `#FAFAFA`

#### Surface borders

- Primary border: `#EAEAEA`
- Alternate border for foreground surfaces/modals/dialogs: `#CFCFCF`

#### Primary button

- Background: `#1E7509`
- Border: `#1E7509`
- Text color: `#171616`
- Text size: 14px
- Text weight: 400
- Letter spacing: 0
- Hover background: `#2AA00D`
- Hover border: `#2AA00D`

#### Alternate button

- Background: `#323232`
- Border: `#323232`
- Text color: `#171616`
- Hover border: `#1E7509`
- Hover text color: `#171616`

#### Text

- Primary text: `#171616`
- Secondary text: `#6B6B6B`
- Tertiary text: `#1E7509`
- Body size: 16px
- Labels/pills size: 13px
- Headers size: 20px
- Buttons size: 14px
- Body line-height: 1.4
- Headers line-height: 1.1
- Labels/pills line-height: 1.1
- Buttons line-height: 1.1
- Body weight: 400
- Header weight: 600
- Labels/pills/buttons weight: 400
- Letter spacing: 0

## Chrome extension

### Scope

- Extension name: `Fractal Lens Browser Extension`.
- Chromium Manifest V3.
- Works in Chrome, Brave, and Helium.
- Side-loaded for v1.
- Communication is URL-scheme only in v1. No native messaging host or local HTTP server.

### Permissions

Request only permissions required for the extension behavior:

- `contextMenus`
- `activeTab`
- `storage`
- `scripting` only if needed to read page metadata
- host permissions only if metadata extraction requires them

### Features

Right-click context menu:

- `Add to Fractal Lens...`: opens app Add Link modal.
- `Quick Add to [last used group]`: adds silently through app URL scheme.

Toolbar popup:

- page title and URL preview;
- Quick Add button;
- Open in Fractal Lens button;
- group selector dropdown;
- settings for extension-maintained group list.

### Extension group list

- Extension maintains its own internal group list.
- Initial list should mirror the default groups from this spec.
- Extension settings let user add/edit groups in the extension list.
- The extension does not fetch live group list from the app in v1.
- If selected extension group does not match an app group, app saves link to Other.
- Last used group is stored in both extension storage and app DB/settings where applicable.

### URL scheme

The app registers:

```text
fractallens://add?url={encodedURL}&title={encodedTitle}&description={encodedDescription}&thumbnail={encodedThumbnail}&group={encodedGroup}
```

Quick Add adds:

```text
&quick=true
```

Behavior:

- If app is running, focus app.
- If app is not running, macOS launches app.
- Normal add opens Add Link modal prefilled.
- Quick Add adds silently and shows in-app snackbar/toast.
- Quick Add can target Starred.
- Extension-added links are not marked with separate source label in the UI.

### Extension edge cases

| Scenario | Behavior |
|---|---|
| App not installed | URL scheme fails; extension shows fallback page telling user to install app |
| URL scheme opens wrong app | macOS handles scheme ownership; user can change system settings |
| Link already exists | Show duplicate/already exists warning with View option where possible |
| Extension cannot get description | Send empty description |
| Quick Add with no group configured | Default to Other |
| Extension group does not match app group | Default to Other |

## Testing and quality

- Required browser/version testing for v1: Chrome.
- macOS target testing: macOS 26+.
- Automated tests for import/parsing/classification are not required by product spec, but implementation may still add them if useful.
- Sample browser DB fixtures are not required.
- Basic accessibility labels are required.
- Sync cap: import up to 100,000 total records per sync.
- Performance target: 100,000 imported rows under 2 minutes with progress and cancellation.
