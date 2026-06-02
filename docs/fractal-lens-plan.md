# Plan for Fractal Lens app production

## Summary

- `fractal-lens-plan.md` - implementation-ready, phased build plan for Fractal Lens, 
- based on `fractal-lens-specs.md` and,
- the answered decisions in `fractal-lens-questions.md`.

The plan uses an **MVP-phased roadmap**: start with the architecture, database, import, dedupe, groups, search, and core UI; then add Markdown export, backup/restore, theme editing, extension support, Spotlight, signing, and release packaging.

## Build Milestones

1. **Purpose and Build Strategy**
   - Fractal Lens is a native SwiftUI/AppKit macOS app for macOS 26+.
   - the build should be local-first, SQLite/GRDB-backed, and distributed as local build that runs on the owner’s macOS 26.3.1 machine; Chrome import validates against real browser data.
   - MVP delivery is phased, but the architecture must support the full spec.

2. **Milestone 0: Project Setup**
   - Create SwiftUI macOS app project with bundle ID `in.fractalmandala.fractallens`.
   - Add dependencies: GRDB.swift, SwiftSoup, html-to-markdown-swift, YAML encoder/serializer.
   - Establish app modules/layers:
     - App shell and navigation.
     - Persistence.
     - Browser import.
     - URL normalization.
     - Classification.
     - Metadata/thumbnail fetching.
     - Markdown export.
     - Backup/restore.
     - Extension URL-scheme handling.
   - Add migration infrastructure from v1.

3. **Milestone 1: Persistence and Core Data Model**
   - Implement SQLite schema:
     - `links`
     - `link_visits`
     - `groups`
     - `link_groups`
     - `deleted_urls`
     - `browser_sources`
     - `themes`
     - `sync_runs`
   - Implement field-level edit locks:
     - `titleUserEdited`
     - `descriptionUserEdited`
     - `thumbnailUserEdited`
     - `groupAssignmentUserEdited`
   - Implement `link_groups.assignmentType`:
     - `rule`
     - `manualInclude`
     - `manualExclude`
   - Implement default groups with colors and rules.
   - Seed non-deletable special groups: Starred and Other.
   - Store app preferences in UserDefaults, with backup serialization to `settings.json`.

4. **Milestone 2: URL Normalization and Dedupe**
   - Implement normalized URL generation.
   - Preserve ordinary query params.
   - Strip `utm_*`, `fbclid`, `gclid`.
   - Ignore fragments.
   - Merge `http`/`https`.
   - Merge trailing slash variants.
   - Normalize YouTube URL variants.
   - Normalize Google Drive file variants by file ID, including Drive/account redirect wrapper URLs that carry a `continue` or `followup` URL.
   - Store original URL and normalized URL.
   - Make normalized URL the canonical dedupe key.
   - Do not follow redirects or fetch canonical URLs for v1 dedupe.
   - Add a maintenance dedupe pass that runs at startup and after sync to merge existing rows whose current canonical URL now matches, while preserving visits, browser sources, and group memberships.

5. **Milestone 3: Browser Import**
   - Detect Chrome, Brave, and Helium.
   - Support folder picker and Full Disk Access guidance.
   - Copy browser `History`, `Bookmarks`, and related files to temp storage before reading.
   - Import all profiles without exposing profile-level controls.
   - Import history and bookmarks.
   - Support bookmark-only import option.
   - Ignore incognito/private history.
   - Do not import bookmark folder structure.
   - Track browser source presence without storing profile names.
   - Implement launch auto-scan and manual Sync button.
   - Implement per-browser progress, cancellation, batching, and partial results.
   - Implement browser-source deletion cleanup and app-user deletion tombstones.

6. **Milestone 4: Metadata and Thumbnails**
   - Fetch metadata on import and manual add/edit saves.
   - Populate title, description, and thumbnail unless field-level user locks prevent overwrite.
   - Use page metadata tags for description and image.
   - Retry failed metadata fetches only on user trigger.
   - Lazy-load thumbnails on view.
   - Cache thumbnails on disk.
   - Use live web fetches only; no browser cache dependency.
   - Provide bundled group-specific fallback thumbnails when metadata thumbnails fail.

7. **Milestone 5: Smart Groups and Classification**
   - Implement group matching against URL, title, description, or all fields.
   - Provide Create/Edit Group UI for editing whitelist, blacklist, rule target, and logic values that drive auto-classification.
   - Support substring rules and typed rules.
   - Support registrable-domain/subdomain matching.
   - Tokenize keyword matching so `ai` does not match `mail`.
   - Use case-sensitive matching.
   - Apply OR semantics within whitelist and blacklist.
   - Blacklist overrides whitelist.
   - Reclassify on import and rule edits.
   - Preserve `manualInclude` and `manualExclude`.
   - Recalculate Other after non-Other groups.
   - Exclude Starred from auto-classification.
   - Make reclassification cancellable with progress.

8. **Milestone 6: Core App UI**
   - Build native SwiftUI/AppKit shell:
     - left sidebar;
     - main content area;
     - optional right theme editor sidebar.
   - Implement History, Time View, and group navigation in the sidebar.
   - Do not render a duplicate top tab row in v1.
   - Remember window size/position and last selected sidebar view.
   - Implement menu bar extra behavior:
     - closing main window hides it;
     - Cmd+Q quits.
   - Implement list/grid view modes and per-view preferences.
   - Implement link cards and compact rows.
   - Render actual thumbnail images where metadata provides a thumbnail URL, with fallback icons when loading fails.
   - In History view, omit group badges from compact rows so each link remains a single-line item.
   - Clicking a card/row opens Edit Link; Cmd-clicking a card/row opens the link in browser.
   - Implement group-specific Pin to Top action on group-view link cards/rows:
     - pinned links always render before unpinned links in that group;
     - multiple pinned links sort title A-Z;
     - pin state is stored on `link_groups`.
   - Make Browser Sync panel toggleable with close/open UI and Cmd+B.
   - Make bottom console toggleable with close/open UI and Cmd+J.
   - Implement sidebar group list, counts, reorder, and top action row:
     - Add Group;
     - Add Link;
     - Theme Editor.
   - Keep the sidebar as one continuous background surface from top to bottom.
   - Keep view-mode selection in the main toolbar for the currently visible view.
   - Implement modals:
     - Add/Edit Link.
     - Create/Edit Group.
   - Implement delete confirmations and 5-second undo banners.
   - Implement empty/loading/error states from the spec.

9. **Milestone 7: Search, Sorting, Pagination**
   - Implement current-view search over title, URL, description.
   - Implement global search over title, URL, description.
   - Add fuzzy matching.
   - Exclude tombstoned links.
   - Show global search results grouped by History/group source.
   - Show duplicate group memberships in global search results.
   - Implement History pagination.
   - Implement Time View lazy section loading.
   - Implement Group View infinite scroll.
   - Implement sort options:
     - Most Recent.
     - Oldest.
     - Title A-Z.
     - Title Z-A.
     - Most Visited.
   - Persist group sort preferences.

10. **Milestone 8: Browser Routing and Link Opening**
    - Detect installed Chrome, Brave, and Helium bundle IDs.
    - Store preferred browser per group.
    - Open group links in that group’s preferred browser.
    - Show browser dropdown if:
      - preferred browser is missing;
      - multiple groups conflict;
      - user opens from History/Time View and wants override.
    - Default conflict/missing-browser dropdown selection to Chrome.
   - Support temporary open-with override.
   - Preserve explicit open icon/dropdown behavior separately from card/row click behavior.

11. **Milestone 9: Markdown Export**
    - Implement single-link Markdown export.
    - Do not expose bulk Markdown export in v1 UI or keyboard shortcuts.
    - Use unauthenticated HTTP.
    - Follow redirects.
    - Timeout after 15 seconds.
    - Parse with SwiftSoup.
    - Prefer `<article>`, then `<main>`, then `<body>`.
    - Strip script/style/nav/footer.
    - Convert with html-to-markdown-swift plugins:
      - CommonMark.
      - GFM.
      - Typography.
      - YouTube embeds.
    - Generate YAML frontmatter through encoder.
    - Sanitize filenames with lowercase title slugs.
    - Default to remote image URLs.
   - Offer optional image download.
   - On failure, still save frontmatter plus explanatory note.
   - Show toast notifications for export started, export completed, and export error with error message.

12. **Milestone 10: Backup and Restore**
    - Implement `.fractallensarchive` package export:
      - `manifest.json`
      - `database.sqlite`
      - `thumbnails/`
      - `settings.json`
      - `themes.json`
    - Do not compress or encrypt archives in v1.
    - Do not include tombstones.
    - Implement Replace and Merge restore.
    - Archive settings override current settings during merge.
    - Archive group settings override current group conflicts.
    - Archive user-edited fields override current values.
    - Require restart after restore/import.

13. **Milestone 11: Theme Editor**
    - Implement dark/light theme token system.
    - Seed default tokens from the spec.
    - Add right-sidebar Theme Editor.
    - Support live color editing through hex fields and color picker spectrum.
    - Support saving named themes with type `dark` or `light`.
    - Persist themes in DB and current preference in UserDefaults.
    - Apply theme changes live.

14. **Milestone 12: Chrome Extension**
    - Create Manifest V3 extension named `Fractal Lens Browser Extension`.
    - Use side-loading for v1.
    - Request only required permissions:
      - `contextMenus`
      - `activeTab`
      - `storage`
      - `scripting` only if metadata extraction requires it
      - host permissions only if needed
    - Add context menu actions:
      - Add to Fractal Lens.
      - Quick Add to last used group.
    - Add toolbar popup:
      - URL/title preview.
      - Quick Add.
      - Open in Fractal Lens.
      - group selector.
      - extension-owned group settings.
    - Use URL scheme only:
      - `fractallens://add?...`
      - `quick=true` for silent add.
    - Maintain extension group list separately from app group list.
    - Default to Other if selected extension group does not exist in app.
    - Store last used group in extension storage and app settings where applicable.

15. **Milestone 13: macOS Integration and Release**
    - Add drag-and-drop URL support.
    - Add Spotlight indexing.
    - Add keyboard shortcuts from the spec.
    - Add basic accessibility labels.
    - Bundle Google Sans font files supplied by owner.
    - Prepare personal v1: local build only.
    - Verify macOS 26+ target.
    - Verify Chrome import at minimum.

## Key Interfaces and Contracts

- `URLNormalizer.normalize(originalUrl) -> normalizedUrl`
  - Must implement the exact dedupe rules from the spec.
- `BrowserImporter.sync(browser, includeHistory) -> SyncRun`
  - Copies browser DBs to temp before reading.
  - Writes links, visits, browser source rows, and sync status.
- `Classifier.reclassify(scope) -> Progress`
  - Applies group rules while preserving manual overrides.
- `MetadataFetcher.fetch(url) -> PageMetadata`
  - Fetches title, description, thumbnail.
  - Respects field-level edit locks before applying.
- `MarkdownExporter.export(linkId, options) -> ExportResult`
  - Supports per-link export in v1.
  - Uses unauthenticated fetch.
  - Always produces a file, even if content fetch fails.
- `ArchiveService.export/import`
  - Reads/writes `.fractallensarchive` packages.
- `URLSchemeHandler.handle(fractallens://add...)`
  - Opens modal or quick-adds silently depending on `quick=true`.

## Test Plan

- **URL normalization:** tracking params stripped; query params preserved; fragments ignored; http/https merged; trailing slashes merged; YouTube variants deduped.
- **Import:** Chrome test import; temp-copy behavior; bookmark-only mode; locked DB error; cancellation; per-browser progress.
- **Dedupe:** same normalized URL across browsers merges into one link with merged sources and visits.
- **Deletion:** browser-source deletion removes source occurrence; user deletion tombstones; tombstone prevents re-import; manual re-add clears tombstone.
- **Groups:** default groups seed correctly; rules classify; blacklist wins; manual include/exclude survives reclassification; Other recalculates correctly; Starred remains manual.
- **Time View:** same link appears in every period where it has a visit; one row/card per unique link per period.
- **Search:** current-view/global fuzzy search over title, URL, description; tombstoned links excluded.
- **UI:** sidebar navigation is the only visible view/group navigation; per-view list/grid toggles persist; window state persists; group reorder changes sidebar order; modals save/cancel/undo correctly.
- **Routing:** preferred browsers open correctly; missing/conflicting browser shows dropdown defaulted to Chrome.
- **Markdown export:** successful per-link HTML export; timeout fallback; non-HTML fallback; YAML escaping; filename slugging; bulk export is unreachable in v1 UI.
- **Backup/restore:** archive structure correct; replace restore works; merge restore applies archive-over-current conflict policy.
- **Extension:** URL scheme opens app; normal add pre-fills modal; quick add silently adds; missing group defaults to Other.
- **Release:** local build runs on the owner’s macOS 26.3.1 machine; Chrome import validates against real browser data.

## Assumptions and Defaults

- The build should follow MVP phases, not an all-at-once feature push.
- Chrome is the minimum required browser test target for v1, even though architecture supports Brave and Helium.
- Individual `link_visits` should be implemented rather than period buckets, because it is simpler and supports Time View correctly.
- UserDefaults remains the primary settings store; backup exports it to `settings.json`.
- Native messaging/local HTTP extension communication is deferred beyond v1.
- Authenticated Markdown export is deferred beyond v1.
- Advanced accessibility and high-contrast mode are out of scope for v1, but basic labels and Dynamic Type/larger text support are required.


## Fixes v1

### Summary

This fixes round is scheduled after **Milestone 11: Theme Editor** and before **Milestone 12: Chrome Extension**, even though it is appended here at the end of the roadmap document. It tightens the app shell, removes duplicate navigation/search controls, updates default classification, improves thumbnail behavior, and handles Google Search imports more cleanly.

### Key Changes

- App shell cleanup:
  - Make the full sidebar one continuous background surface from top to bottom, using `/03stations/fractal-lens/docs/fractal-lens-sidebar-explainer.png` as the visual reference.
  - Apply the `div#1440wMAIN` Figma reference proportions: 260px left sidebar, dense central panels, compact main toolbar, and 320px right Theme Editor sidebar.
  - Remove the grid/list toggle from the sidebar.
  - Remove the main top tabs row for History, Time View, and groups; sidebar navigation becomes the only visible view/group navigation.
  - Keep view-mode selection inside the relevant main view only if still needed by that view.
  - Style grid cards as compact dark cards with real/fallback thumbnails, group-color pills, and a labeled action row.
- Search and export cleanup:
  - In the main search area, remove separate buttons for Search, Search All Links, and Bulk Download.
  - Replace them with a single scoped/global search toggle: current tab vs all links.
  - Remove bulk Markdown download from all UI and v1 behavior; Markdown export is per-link only.
  - Treat this section as superseding earlier bulk-export references in Milestone 9, Key Interfaces, and Test Plan.
- Group and classification fixes:
  - Ensure the default `Social` group is seeded with domain rules for `facebook.com`, `instagram.com`, and `linkedin.com`, including subdomains.
  - If a link is classified into `AI Chat`, rule-based classification should not also add it to other normal groups; only the user can manually add it to Starred.
  - Use the classification draft only to clarify ordering between explicit domain rules and content/keyword rules; do not replace the existing multi-group rule system or manual override behavior.
  - Preserve existing rules: blacklist wins, manual include/exclude survives reclassification, Starred remains manual, and Other remains fallback-only.
- Thumbnail fixes:
  - Add bundled fallback thumbnail assets from `/03stations/fractal-lens/docs/thumbnails` into the app resource bundle.
  - Use group-specific fallback images when no real thumbnail is available:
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
  - Prefer real YouTube video thumbnails over fallback images by deriving thumbnails from YouTube video IDs when metadata does not provide one.
- Modal and import fixes:
  - Edit Link modal closes when the user clicks outside the modal or presses `Escape`.
  - For Google Search URLs, extract the `q` query value and use the decoded search query as the link title.
  - Do not display or import blank Google Search URLs where `q` is empty.

### Test Plan

- Sidebar renders as one continuous surface, with no separate header/list background break.
- The app shell visually follows the `div#1440wMAIN` reference: compact sidebar actions, dense browser panel, compact search/sort/view row, compact card grid, and 320px theme sidebar.
- Sidebar no longer contains the grid/list toggle, and the main tab row is gone.
- Main search area only exposes current-tab/global search scope control.
- Bulk Markdown export cannot be reached from cards, rows, search, menus, toolbar, or keyboard shortcuts.
- Social group seeds correctly and classifies Facebook, Instagram, and LinkedIn URLs including subdomains.
- AI Chat classified links are not also rule-classified into other normal groups; Starred remains manual.
- Manual group overrides still survive reclassification.
- Grid cards show real thumbnails when available and the correct group fallback image when not.
- Grid card tag pills use the default color of the group they represent.
- YouTube links derive and show video thumbnails before falling back.
- Edit Link modal closes on outside click and `Escape`, without saving unsaved changes unless the existing save flow is explicitly invoked.
- Google Search links with non-empty `q` values get readable titles; Google Search links with empty `q` are excluded.

### Assumptions

- The visible sidebar is now the source of truth for navigation; any internal route/tab state may remain if needed but should not render as a duplicate top tab bar.
- Bulk Markdown export is removed from v1 product behavior, not merely hidden from one button.
