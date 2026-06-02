import AppKit
import Foundation
import FractalLensCore
import GRDB
import Observation
import UniformTypeIdentifiers

@MainActor
@Observable
final class AppShellModel {
	private(set) var database: FractalLensDatabase?
	private(set) var contentStore: AppContentStore?
	private(set) var groups: [SidebarGroupItem] = []
	private(set) var historyLinkCount = 0
	private(set) var historyLinks: [LinkListItem] = []
	private(set) var groupLinks: [String: [LinkListItem]] = [:]
	private(set) var timeSections: [TimeSection] = []
	private(set) var globalSearchSections: [GlobalSearchSection] = []
	private(set) var installedBrowsers: Set<SourceBrowser> = []
	private(set) var themes: [FractalTheme] = []
	var errorMessage: String?
	var toast: ToastMessage?
	private(set) var syncLog: [SyncLogEntry] = []
	private(set) var progress = SyncProgressState()
	private(set) var isSyncing = false
	private var syncTask: Task<Void, Never>?

	var selectedTab: AppTab = .history {
		didSet {
			UserDefaults.standard.set(selectedTab.id, forKey: "FractalLens.selectedTab")
			searchText = ""
		}
	}
	var modalRoute: ModalRoute?
	var undoBanner: UndoBanner?
	var showThemeEditor = false
	var externalAddDraft: LinkDraft?
	var prefilledAddURL = ""
	var showBrowserSyncPanel = true
	var showConsolePanel = true
	var browserSyncPanelHeight = 161.0
	var consolePanelHeight = 120.0
	var currentThemeTokens = DefaultThemes.dark
	var selectedThemeID = DefaultThemes.darkID
	var editableThemeName = "Default Dark"
	var editableThemeMode = ThemeMode.dark
	var editableThemeTokens = DefaultThemes.dark
	var includeHistory = true
	var browserSyncTimeRange = BrowserSyncTimeRange.last90Days {
		didSet {
			UserDefaults.standard.set(browserSyncTimeRange.rawValue, forKey: "FractalLens.browserSyncTimeRange")
		}
	}
	var selectedBrowsers: Set<SourceBrowser> = []
	var customRoots: [SourceBrowser: URL] = [:]
	var globalViewMode: ViewMode = .grid
	var viewModes: [String: ViewMode] = [
		AppTab.history.id: .list,
		AppTab.time.id: .list
	] {
		didSet { saveViewModes() }
	}
	var groupSortOptions: [String: SortOption] = [:] {
		didSet { saveGroupSortOptions() }
	}
	var searchText = ""
	var globalSearchText = ""
	var isGlobalSearchActive = false
	var selectedLinkID: String?
	var historyLimit = 1000
	var groupLimits: [String: Int] = [:]

	let syncRecordCap = 100_000
	let browserSyncPanelHeightRange = 140.0...260.0
	let consolePanelHeightRange = 90.0...260.0
	private let appSettingsStore = AppSettingsStore()
	private let themeTokenStore = ThemeTokenStore()

	init() {
		selectedTab = AppTab.from(id: UserDefaults.standard.string(forKey: "FractalLens.selectedTab") ?? "history")
		if let rawRange = UserDefaults.standard.string(forKey: "FractalLens.browserSyncTimeRange"),
		   let range = BrowserSyncTimeRange(rawValue: rawRange) {
			browserSyncTimeRange = range
		}
		loadViewModes()
		loadGroupSortOptions()
	}

	var selectedBrowserCount: Int {
		selectedBrowsers.count
	}

	var canStartSync: Bool {
		!selectedBrowsers.isEmpty && !isSyncing
	}

	var tabs: [AppTab] {
		[.history, .time] + groups.map { .group($0.id) }
	}

	var canLoadMoreCurrentTab: Bool {
		if isGlobalSearchActive { return false }
		switch selectedTab {
		case .history:
			return historyLinks.count >= historyLimit
		case .group(let groupID):
			return (groupLinks[groupID]?.count ?? 0) >= (groupLimits[groupID] ?? 1000)
		case .time:
			return false
		}
	}

	func start() async {
		do {
			let database = try FractalLensDatabase.live()
			self.database = database
			self.contentStore = AppContentStore(database: database)
			let mergedCount = try await LinkMaintenanceService(database: database).mergeDuplicateCanonicalLinks()
			if mergedCount > 0 {
				appendLog("Merged \(mergedCount) duplicate link\(mergedCount == 1 ? "" : "s")")
			}
			try await loadThemes()
			try await reclassifyForDefaultGroupRefreshIfNeeded(database: database)
			refreshBrowserDetection()
			selectedBrowsers = installedBrowsers
			try await reloadContent()
		} catch {
			errorMessage = String(describing: error)
			appendLog("Failed to open database: \(error)")
		}
	}

	func reloadContent() async throws {
		guard let contentStore else { return }
		groups = try await contentStore.sidebarGroups()
		historyLinkCount = try await contentStore.historyLinkCount()
		historyLinks = try await contentStore.historyLinks(limit: historyLimit)
		timeSections = try await contentStore.timeSections()
		var updatedGroupLinks: [String: [LinkListItem]] = [:]
		for group in groups {
			let limit = groupLimits[group.id] ?? 1000
			updatedGroupLinks[group.id] = sort(
				try await contentStore.links(inGroupID: group.id, limit: limit),
				forGroupID: group.id
			)
			viewModes[group.id] = viewModes[group.id] ?? .grid
			groupLimits[group.id] = limit
		}
		groupLinks = updatedGroupLinks
		if !tabs.contains(selectedTab) {
			selectedTab = .history
		}
		if let database {
			try? await SpotlightIndexer().indexAllLinks(database: database)
		}
	}

	func browserStatus(_ browser: SourceBrowser) -> String {
		if customRoots[browser] != nil {
			return "Custom source"
		}
		return installedBrowsers.contains(browser) ? "Detected" : "Not detected"
	}

	func toggleBrowser(_ browser: SourceBrowser, selected: Bool) {
		if selected {
			selectedBrowsers.insert(browser)
		} else {
			selectedBrowsers.remove(browser)
		}
	}

	func chooseSource(for browser: SourceBrowser) {
		let panel = NSOpenPanel()
		panel.title = "Choose \(browser.rawValue) app or profile root"
		panel.message = "Select \(browser.rawValue).app in Applications, or select its Application Support profile root."
		panel.canChooseFiles = true
		panel.canChooseDirectories = true
		panel.allowsMultipleSelection = false
		panel.treatsFilePackagesAsDirectories = false
		panel.allowedContentTypes = [.applicationBundle, .folder]
		if panel.runModal() == .OK, let url = panel.url {
			let root = BrowserDataLocator.browserRoot(for: url, browser: browser)
			customRoots[browser] = root
			selectedBrowsers.insert(browser)
			refreshBrowserDetection()
			appendLog("\(browser.rawValue) source selected")
		}
	}

	func sync() async {
		guard let database else { return }
		guard canStartSync else { return }
		isSyncing = true
		errorMessage = nil
		syncLog.removeAll()
		progress = SyncProgressState(title: "Preparing sync", detail: "Scanning selected browsers", fraction: 0, isActive: true)
		appendLog("Starting sync for \(selectedBrowserCount) browser\(selectedBrowserCount == 1 ? "" : "s")")
		defer { isSyncing = false }

		let locator = BrowserDataLocator(browserRoots: BrowserDataLocator.mergedBrowserRoots(customRoots: customRoots))
		let classifier = GroupClassifier(
			database: database,
			progress: { [weak self] event in
				Task { @MainActor in
					if event.processedLinks == 1 {
						self?.appendLog("Classifying imported history...")
					}
					if event.processedLinks == event.totalLinks {
						self?.appendLog("Classified \(event.totalLinks) links")
					}
					self?.progress = SyncProgressState(
						title: "Classifying links",
						detail: event.message,
						fraction: event.totalLinks == 0 ? 0 : Double(event.processedLinks) / Double(event.totalLinks),
						isActive: true
					)
				}
			}
		)
		let service = BrowserImportService(
			database: database,
			locator: locator,
			metadataFetcher: LivePageMetadataFetcher(),
			metadataEnrichmentMode: .background,
			classifier: classifier,
			progress: { [weak self] event in
				Task { @MainActor in
					self?.appendLog(event.message)
					let total = event.totalCount ?? self?.syncRecordCap ?? 100_000
					let fraction = total == 0 ? 0 : min(1, Double(event.importedCount) / Double(total))
					if event.message.hasPrefix("Fetching metadata") {
						self?.progress = SyncProgressState(
							title: "Fetching page metadata",
							detail: event.message,
							fraction: 0,
							isActive: true
						)
					} else if event.message.hasPrefix("Fetched metadata") {
						self?.progress = SyncProgressState(
							title: "Metadata complete",
							detail: event.message,
							fraction: 1,
							isActive: false
						)
						try? await self?.reloadContent()
					} else {
						self?.progress = SyncProgressState(
							title: "Importing \(event.browser.rawValue)",
							detail: event.message,
							fraction: fraction,
							isActive: true
						)
					}
				}
			}
		)

		do {
			let browsers = SourceBrowser.allCases.filter { selectedBrowsers.contains($0) }
			for browser in browsers {
				appendLog("Importing \(browser.rawValue) history...")
			}
			let result = try await service.sync(
				BrowserSyncRequest(
					browsers: browsers,
					includeHistory: includeHistory,
					maxRecords: syncRecordCap,
					timeRange: browserSyncTimeRange
				)
			)
			if result.status == SyncRunStatus.cancelled.rawValue {
				appendLog("Sync cancelled")
				progress = SyncProgressState(title: "Sync cancelled", detail: "Partial results were preserved", fraction: progress.fraction, isActive: false)
				try await reloadContent()
				return
			}
			appendLog("Imported \(result.importedCount) records")
			appendLog("Classified imported history")
			let mergedCount = try await LinkMaintenanceService(database: database).mergeDuplicateCanonicalLinks()
			if mergedCount > 0 {
				appendLog("Merged \(mergedCount) duplicate link\(mergedCount == 1 ? "" : "s")")
			}
			progress = SyncProgressState(title: "Sync complete", detail: "Imported \(result.importedCount) records", fraction: 1, isActive: false)
			try await reloadContent()
		} catch {
			errorMessage = String(describing: error)
			progress = SyncProgressState(title: "Sync failed", detail: String(describing: error), fraction: 0, isActive: false)
			appendLog("Sync failed: \(error)")
		}
	}

	func beginSync() {
		guard canStartSync else { return }
		syncTask = Task { @MainActor in
			await sync()
			syncTask = nil
		}
	}

	func cancelSync() {
		guard isSyncing else { return }
		syncTask?.cancel()
		appendLog("Cancelling sync...")
		progress = SyncProgressState(title: "Cancelling sync", detail: "Stopping after the current batch", fraction: progress.fraction, isActive: true)
	}

	func viewMode(for tab: AppTab) -> ViewMode {
		switch tab {
		case .group(let id):
			viewModes[id] ?? globalViewMode
		default:
			viewModes[tab.id] ?? .list
		}
	}

	func setViewMode(_ mode: ViewMode, for tab: AppTab) {
		switch tab {
		case .group(let id):
			viewModes[id] = mode
		default:
			viewModes[tab.id] = mode
		}
	}

	private func loadViewModes() {
		guard let data = UserDefaults.standard.data(forKey: "FractalLens.viewModes"),
			  let raw = try? JSONDecoder().decode([String: ViewMode].self, from: data) else {
			return
		}
		viewModes.merge(raw) { _, new in new }
	}

	private func saveViewModes() {
		guard let data = try? JSONEncoder().encode(viewModes) else { return }
		UserDefaults.standard.set(data, forKey: "FractalLens.viewModes")
	}

	private func loadGroupSortOptions() {
		guard let data = UserDefaults.standard.data(forKey: "FractalLens.groupSortOptions"),
			  let raw = try? JSONDecoder().decode([String: SortOption].self, from: data) else {
			return
		}
		groupSortOptions = raw
	}

	private func saveGroupSortOptions() {
		guard let data = try? JSONEncoder().encode(groupSortOptions) else { return }
		UserDefaults.standard.set(data, forKey: "FractalLens.groupSortOptions")
	}

	func beginAddLink(url: String = "") {
		prefilledAddURL = url
		externalAddDraft = nil
		modalRoute = .addLink
	}

	func dismissTopmostOverlay() {
		if modalRoute != nil {
			modalRoute = nil
			externalAddDraft = nil
			return
		}
		if undoBanner != nil {
			undoBanner = nil
			return
		}
		if toast != nil {
			toast = nil
			return
		}
		if isGlobalSearchActive {
			clearGlobalSearch()
		}
	}

	func handleExternalURL(_ url: URL) async {
		guard let database else { return }
		do {
			let handler = URLSchemeHandler(
				database: database,
				metadataFetcher: nil,
				classifier: GroupClassifier(database: database),
				appSettingsStore: appSettingsStore
			)
			let result = try await handler.handle(url)
			switch result {
			case .presentAddLink(let request):
				externalAddDraft = LinkDraft(request: request, groups: groups)
				prefilledAddURL = request.url
				modalRoute = .addLink
			case .quickAdded:
				showToast("Quick added link", kind: .success)
				appendLog("Quick added link from browser extension")
				try await reloadContent()
			case .duplicate:
				showToast("Link already exists", kind: .info)
				appendLog("Browser extension link already exists")
				try await reloadContent()
			}
		} catch {
			errorMessage = "Could not handle browser extension URL: \(error)"
		}
	}

	func currentLinks() -> [LinkListItem] {
		switch selectedTab {
		case .history:
			return filtered(sort(historyLinks, forGroupID: nil))
		case .time:
			return filtered(timeSections.flatMap(\.links))
		case .group(let id):
			return filtered(groupLinks[id] ?? [])
		}
	}

	func exportableCurrentLinks() -> [LinkListItem] {
		if isGlobalSearchActive {
			var seen = Set<String>()
			return globalSearchSections.flatMap(\.links).filter { link in
				seen.insert(link.id).inserted
			}
		}
		return currentLinks()
	}

	func currentTimeSections() -> [TimeSection] {
		timeSections.compactMap { section in
			let links = filtered(section.links)
			guard !links.isEmpty else { return nil }
			return TimeSection(title: section.title, links: links)
		}
	}

	func activateGlobalSearch() {
		isGlobalSearchActive = true
		globalSearchText = searchText
		Task { await refreshGlobalSearch() }
	}

	func switchToTab(atOneBasedIndex index: Int) {
		let availableTabs = tabs
		let zeroBased = index - 1
		guard availableTabs.indices.contains(zeroBased) else { return }
		selectedTab = availableTabs[zeroBased]
	}

	func clearGlobalSearch() {
		isGlobalSearchActive = false
		globalSearchText = ""
		globalSearchSections = []
	}

	func refreshGlobalSearch() async {
		guard let contentStore else { return }
		do {
			globalSearchSections = try await contentStore.globalSearch(query: globalSearchText)
		} catch {
			errorMessage = "Could not search globally: \(error)"
		}
	}

	func loadMoreCurrentTab() async {
		switch selectedTab {
		case .history:
			historyLimit += 100
		case .group(let groupID):
			groupLimits[groupID] = (groupLimits[groupID] ?? 1000) + 100
		case .time:
			return
		}
		try? await reloadContent()
	}

	func saveLink(_ draft: LinkDraft) async {
		guard let database else { return }
		do {
			let normalized = try URLNormalizer().normalize(originalURL: draft.url)
			let now = Date()
			let savedLinkID = try await database.writer.write { db -> String in
				if var existing = try Link.filter(Column("normalizedUrl") == normalized).fetchOne(db) {
					existing.originalUrl = draft.url
					existing.title = draft.title
					existing.description = draft.description.isEmpty ? nil : draft.description
					existing.thumbnail = draft.thumbnail.isEmpty ? nil : draft.thumbnail
					existing.isStarred = draft.isStarred
					existing.titleUserEdited = !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
					existing.descriptionUserEdited = !draft.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
					existing.thumbnailUserEdited = !draft.thumbnail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
					existing.manuallyAdded = true
					existing.updatedAt = now
					try existing.update(db)
					return existing.id
				} else {
					try DeletedURL.deleteOne(db, key: normalized)
					let link = Link(
						originalUrl: draft.url,
						normalizedUrl: normalized,
						title: draft.title,
						description: draft.description.isEmpty ? nil : draft.description,
						thumbnail: draft.thumbnail.isEmpty ? nil : draft.thumbnail,
						isStarred: draft.isStarred,
						titleUserEdited: !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
						descriptionUserEdited: !draft.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
						thumbnailUserEdited: !draft.thumbnail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
						manuallyAdded: true,
						createdAt: now,
						updatedAt: now
					)
					try link.insert(db)
					return link.id
				}
			}
			try await saveManualGroupAssignments(linkID: savedLinkID, selectedGroupIDs: draft.groupIDs)
			try await fetchMissingMetadata(forLinkID: savedLinkID, originalURL: normalized)
			appendLog("Saved link")
			try await reloadContent()
			externalAddDraft = nil
			modalRoute = nil
		} catch {
			errorMessage = "Could not save link: \(error)"
		}
	}

	func saveGroup(_ draft: GroupDraft) async {
		guard let database else { return }
		let now = Date()
		do {
			try await database.writer.write { db in
				if var existing = try FractalGroup.fetchOne(db, key: draft.id) {
					existing.name = draft.name
					existing.color = draft.color
					existing.description = draft.description.isEmpty ? nil : draft.description
					existing.logic = draft.logic.isEmpty ? nil : draft.logic
					existing.whitelist = try rulesJSON(from: draft.whitelistRulesText)
					existing.blacklist = try rulesJSON(from: draft.blacklistRulesText)
					existing.preferredBrowser = draft.preferredBrowser
					existing.updatedAt = now
					try existing.update(db)
				} else {
					let maxOrder = try Int.fetchOne(db, sql: "SELECT MAX(sortOrder) FROM groups") ?? 0
					try FractalGroup(
						id: draft.id,
						name: draft.name,
						description: draft.description.isEmpty ? nil : draft.description,
						logic: draft.logic.isEmpty ? nil : draft.logic,
						whitelist: try rulesJSON(from: draft.whitelistRulesText),
						blacklist: try rulesJSON(from: draft.blacklistRulesText),
						color: draft.color,
						preferredBrowser: draft.preferredBrowser,
						sortOrder: maxOrder + 1,
						createdAt: now,
						updatedAt: now
					).insert(db)
				}
			}
			appendLog("Saved group \(draft.name)")
			try await GroupClassifier(database: database).reclassify(ReclassificationRequest())
			try await reloadContent()
			modalRoute = nil
		} catch {
			errorMessage = "Could not save group: \(error)"
		}
	}

	func moveGroups(from source: IndexSet, to destination: Int) {
		var reordered = groups
		reordered.move(fromOffsets: source, toOffset: destination)
		groups = reordered
		Task { await persistGroupOrder(reordered) }
	}

	func requestDeleteLink(_ link: LinkListItem) {
		undoBanner = UndoBanner(message: "Link deleted.", kind: .link(link))
		Task { await deleteLink(link) }
	}

	func selectLink(_ link: LinkListItem) {
		selectedLinkID = link.id
	}

	func requestDeleteSelectedLink() {
		guard let link = exportableCurrentLinks().first(where: { $0.id == selectedLinkID }) else { return }
		let alert = NSAlert()
		alert.messageText = "Delete this link?"
		alert.informativeText = "It will no longer appear in any group. Links deleted from the app won't re-appear on re-import."
		alert.alertStyle = .warning
		alert.addButton(withTitle: "Delete")
		alert.addButton(withTitle: "Cancel")
		if alert.runModal() == .alertFirstButtonReturn {
			requestDeleteLink(link)
		}
	}

	func toggleStar(_ link: LinkListItem) async {
		guard let database else { return }
		do {
			try await database.writer.write { db in
				guard var stored = try Link.fetchOne(db, key: link.id) else { return }
				stored.isStarred.toggle()
				stored.updatedAt = Date()
				try stored.update(db)
				if stored.isStarred {
					try db.execute(
						sql: """
						INSERT INTO link_groups (linkId, groupId, assignmentType, createdAt, updatedAt)
						VALUES (?, 'group-starred', 'manualInclude', ?, ?)
						ON CONFLICT(linkId, groupId) DO UPDATE SET assignmentType = 'manualInclude', updatedAt = excluded.updatedAt
						""",
						arguments: [stored.id, Date(), Date()]
					)
				} else {
					try db.execute(
						sql: "DELETE FROM link_groups WHERE linkId = ? AND groupId = 'group-starred'",
						arguments: [stored.id]
					)
				}
			}
			try await reloadContent()
		} catch {
			errorMessage = "Could not update starred state: \(error)"
		}
	}

	func togglePinToTop(_ link: LinkListItem) async {
		guard case .group(let groupID) = selectedTab, let database else { return }
		do {
			try await database.writer.write { db in
				try db.execute(
					sql: """
					UPDATE link_groups
					SET pinnedToTop = CASE WHEN pinnedToTop = 1 THEN 0 ELSE 1 END,
						updatedAt = ?
					WHERE linkId = ? AND groupId = ?
					""",
					arguments: [Date(), link.id, groupID]
				)
			}
			try await reloadContent()
		} catch {
			errorMessage = "Could not update pin: \(error)"
		}
	}

	func open(_ link: LinkListItem, overrideBrowser: SourceBrowser? = nil) async {
		guard let url = URL(string: link.url) else { return }
		let browser = overrideBrowser ?? preferredBrowserForCurrentContext()
		if let browser, open(url, in: browser) {
			appendLog("Opened \(link.title) in \(browser.rawValue)")
			return
		}
		if browser != nil, open(url, in: .chrome) {
			appendLog("Opened \(link.title) in Chrome")
			return
		}
		NSWorkspace.shared.open(url)
		appendLog("Opened \(link.title)")
	}

	func exportMarkdown(_ link: LinkListItem) async {
		guard let database else { return }
		do {
			let outputDirectory = try defaultMarkdownExportDirectory()
			let exporter = MarkdownExporter(database: database, outputDirectory: outputDirectory)
			showToast("Markdown export started", kind: .info)
			appendLog("Exporting Markdown file for \(link.title)")
			let result = try await exporter.export(MarkdownExportRequest(linkIDs: [link.id]))
			showToast("Markdown export completed: \(result.exportedFileURLs.count) file", kind: .success)
			appendLog("Exported Markdown file for \(link.title)")
		} catch {
			errorMessage = "Could not export Markdown: \(error)"
			showToast("Markdown export error: \(error)", kind: .error)
			appendLog("Markdown export failed: \(error)")
		}
	}

	func exportCurrentViewJSON() async {
		let links = exportableCurrentLinks()
		let context = currentExportViewContext()
		guard !links.isEmpty else {
			showToast("No links to export", kind: .info)
			appendLog("JSON export skipped: no links in \(context.title)")
			return
		}

		let panel = NSSavePanel()
		panel.title = "Export Current View as JSON"
		panel.nameFieldStringValue = "\(context.fileName).json"
		panel.canCreateDirectories = true
		panel.allowedContentTypes = [.json]
		guard panel.runModal() == .OK, let selectedURL = panel.url else { return }
		let outputURL = selectedURL.pathExtension.lowercased() == "json"
			? selectedURL
			: selectedURL.appendingPathExtension("json")

		do {
			showToast("JSON export started", kind: .info)
			appendLog("Exporting \(links.count) link\(links.count == 1 ? "" : "s") from \(context.title) as JSON")
			let payload = CurrentViewJSONExport(
				exportedAt: Date(),
				viewID: context.id,
				viewTitle: context.title,
				count: links.count,
				links: links.map(CurrentViewJSONLink.init)
			)
			let encoder = JSONEncoder()
			encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
			encoder.dateEncodingStrategy = .iso8601
			try encoder.encode(payload).write(to: outputURL, options: [.atomic])
			appendLog("Exported JSON current view to \(outputURL.path) (\(links.count) link\(links.count == 1 ? "" : "s"))")
			showToast("JSON export completed", kind: .success)
		} catch {
			errorMessage = "Could not export JSON: \(error)"
			appendLog("JSON export failed: \(error)")
			showToast("JSON export error: \(error)", kind: .error)
		}
	}

	func showToast(_ message: String, kind: ToastMessage.Kind = .info) {
		let toast = ToastMessage(message: message, kind: kind)
		self.toast = toast
		Task { @MainActor in
			try? await Task.sleep(nanoseconds: 3_000_000_000)
			if self.toast?.id == toast.id {
				self.toast = nil
			}
		}
	}

	func exportBackupArchive() async {
		guard let database else { return }
		let panel = NSSavePanel()
		panel.title = "Export Fractal Lens Backup"
		panel.nameFieldStringValue = "Fractal Lens Backup.fractallensarchive"
		panel.canCreateDirectories = true
		guard panel.runModal() == .OK, let selectedURL = panel.url else { return }
		let archiveURL = selectedURL.pathExtension == "fractallensarchive"
			? selectedURL
			: selectedURL.appendingPathExtension("fractallensarchive")
		do {
			showToast("Backup export started", kind: .info)
			let service = try ArchiveService(database: database)
			_ = try await service.exportArchive(to: archiveURL)
			appendLog("Exported backup archive to \(archiveURL.path)")
			showToast("Backup export completed", kind: .success)
		} catch {
			errorMessage = "Could not export backup: \(error)"
			appendLog("Backup export failed: \(error)")
			showToast("Backup export error: \(error)", kind: .error)
		}
	}

	private func currentExportViewContext() -> (id: String, title: String, fileName: String) {
		if isGlobalSearchActive {
			return ("global-search", "Search", "Fractal Lens Search")
		}
		switch selectedTab {
		case .history:
			return (AppTab.history.id, "History", "Fractal Lens History")
		case .time:
			return (AppTab.time.id, "Views", "Fractal Lens Views")
		case .group(let id):
			let title = groups.first { $0.id == id }?.name ?? "Group"
			return (id, title, "Fractal Lens \(sanitizedExportFileName(title))")
		}
	}

	private func sanitizedExportFileName(_ value: String) -> String {
		let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
		let cleaned = value
			.components(separatedBy: invalid)
			.joined(separator: "-")
			.trimmingCharacters(in: .whitespacesAndNewlines)
		return cleaned.isEmpty ? "View" : cleaned
	}

	func importBackupArchive() async {
		guard let database else { return }
		let panel = NSOpenPanel()
		panel.title = "Import Fractal Lens Archive"
		panel.canChooseFiles = false
		panel.canChooseDirectories = true
		panel.allowsMultipleSelection = false
		guard panel.runModal() == .OK, let archiveURL = panel.url else { return }
		let mode: ArchiveRestoreMode
		do {
			mode = try await restoreModeForImport(database: database)
		} catch is CancellationError {
			return
		} catch {
			errorMessage = "Could not inspect current database: \(error)"
			return
		}
		await restoreBackupArchive(from: archiveURL, mode: mode)
	}

	private func restoreModeForImport(database: FractalLensDatabase) async throws -> ArchiveRestoreMode {
		let linkCount = try await database.writer.read { db in
			try Link.fetchCount(db)
		}
		if linkCount == 0 {
			return .replace
		}
		let alert = NSAlert()
		alert.messageText = "Import Fractal Lens Archive"
		alert.informativeText = "Replace deletes current Fractal Lens data before restoring the archive. Merge keeps current data and lets archive settings override conflicts."
		alert.addButton(withTitle: "Merge")
		alert.addButton(withTitle: "Replace")
		alert.addButton(withTitle: "Cancel")
		switch alert.runModal() {
		case .alertFirstButtonReturn:
			return .merge
		case .alertSecondButtonReturn:
			return .replace
		default:
			throw CancellationError()
		}
	}

	private func restoreBackupArchive(from archiveURL: URL, mode: ArchiveRestoreMode) async {
		guard let database else { return }
		do {
			showToast("Backup restore started", kind: .info)
			let service = try ArchiveService(database: database)
			try await service.restoreArchive(from: archiveURL, mode: mode)
			try await LinkMaintenanceService(database: database).mergeDuplicateCanonicalLinks()
			try await GroupClassifier(database: database).reclassify()
			try await reloadContent()
			appendLog("Restored backup archive from \(archiveURL.path) using \(mode.rawValue) mode")
			showToast("Backup restore completed. Restart recommended.", kind: .success)
		} catch {
			errorMessage = "Could not restore backup: \(error)"
			appendLog("Backup restore failed: \(error)")
			showToast("Backup restore error: \(error)", kind: .error)
		}
	}

	func selectTheme(_ theme: FractalTheme) {
		applyTheme(theme)
		var settings = appSettingsStore.load()
		settings.selectedThemeID = theme.id
		settings.selectedThemeMode = ThemeMode(rawValue: theme.type) ?? editableThemeMode
		try? appSettingsStore.save(settings)
	}

	func saveCurrentTheme() async {
		guard let database else { return }
		let trimmedName = editableThemeName.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmedName.isEmpty else {
			showToast("Theme name is required", kind: .error)
			return
		}
		do {
			let tokens = try themeTokenStore.encode(editableThemeTokens)
			let theme = FractalTheme(
				id: selectedThemeID.hasPrefix("theme-default-") ? UUID().uuidString : selectedThemeID,
				name: trimmedName,
				type: editableThemeMode.rawValue,
				tokens: tokens
			)
			try await database.writer.write { db in
				try theme.save(db)
			}
			applyTheme(theme)
			var settings = appSettingsStore.load()
			settings.selectedThemeID = theme.id
			settings.selectedThemeMode = editableThemeMode
			try appSettingsStore.save(settings)
			try await loadThemes()
			appendLog("Theme saved: \(theme.name)")
			showToast("Theme saved", kind: .success)
		} catch {
			errorMessage = "Could not save theme: \(error)"
			showToast("Theme save error: \(error)", kind: .error)
		}
	}

	private func loadThemes() async throws {
		guard let database else { return }
		themes = try await database.writer.read { db in
			try FractalTheme.order(Column("type"), Column("name")).fetchAll(db)
		}
		let settings = appSettingsStore.load()
		let fallbackID = settings.selectedThemeMode == .light ? DefaultThemes.lightID : DefaultThemes.darkID
		let theme = themes.first { $0.id == settings.selectedThemeID }
			?? themes.first { $0.id == fallbackID }
			?? themes.first
		if let theme {
			applyTheme(theme)
		}
	}

	private func reclassifyForDefaultGroupRefreshIfNeeded(database: FractalLensDatabase) async throws {
		let key = "FractalLens.didReclassifyDefaultGroups.aiChatTwitter.v4"
		guard !UserDefaults.standard.bool(forKey: key) else { return }
		try await GroupClassifier(database: database).reclassify()
		UserDefaults.standard.set(true, forKey: key)
		appendLog("Reclassified links for default group updates")
	}

	private func applyTheme(_ theme: FractalTheme) {
		do {
			let tokens = try themeTokenStore.decode(theme.tokens)
			selectedThemeID = theme.id
			editableThemeName = theme.name
			editableThemeMode = ThemeMode(rawValue: theme.type) ?? .dark
			editableThemeTokens = tokens
			currentThemeTokens = tokens
		} catch {
			errorMessage = "Could not load theme: \(error)"
		}
	}

	private func persistGroupOrder(_ reordered: [SidebarGroupItem]) async {
		guard let database else { return }
		do {
			try await database.writer.write { db in
				for (index, group) in reordered.enumerated() {
					try db.execute(
						sql: "UPDATE groups SET sortOrder = ?, updatedAt = ? WHERE id = ?",
						arguments: [index, Date(), group.id]
					)
				}
			}
			try await reloadContent()
		} catch {
			errorMessage = "Could not reorder groups: \(error)"
		}
	}

	private func saveManualGroupAssignments(linkID: String, selectedGroupIDs: Set<String>) async throws {
		guard let database else { return }
		try await database.writer.write { db in
			let normalGroups = try FractalGroup
				.filter(Column("isSpecial") == false)
				.fetchAll(db)
			for group in normalGroups {
				let assignment = try LinkGroup
					.filter(Column("linkId") == linkID && Column("groupId") == group.id)
					.fetchOne(db)
				let selected = selectedGroupIDs.contains(group.id)
				let now = Date()
				if selected {
					try db.execute(
						sql: """
						INSERT INTO link_groups (linkId, groupId, assignmentType, createdAt, updatedAt)
						VALUES (?, ?, 'manualInclude', ?, ?)
						ON CONFLICT(linkId, groupId) DO UPDATE SET assignmentType = 'manualInclude', updatedAt = excluded.updatedAt
						""",
						arguments: [linkID, group.id, now, now]
					)
				} else if assignment?.assignmentType == AssignmentType.manualInclude.rawValue {
					try db.execute(
						sql: "DELETE FROM link_groups WHERE linkId = ? AND groupId = ? AND assignmentType = 'manualInclude'",
						arguments: [linkID, group.id]
					)
				} else if assignment?.assignmentType == AssignmentType.rule.rawValue {
					try db.execute(
						sql: """
						INSERT INTO link_groups (linkId, groupId, assignmentType, createdAt, updatedAt)
						VALUES (?, ?, 'manualExclude', ?, ?)
						ON CONFLICT(linkId, groupId) DO UPDATE SET assignmentType = 'manualExclude', updatedAt = excluded.updatedAt
						""",
						arguments: [linkID, group.id, now, now]
					)
				}
			}
		}
	}

	private func fetchMissingMetadata(forLinkID linkID: String, originalURL: String) async throws {
		guard let database else { return }
		guard let url = URL(string: originalURL) else { return }
		do {
			let metadata = try await LivePageMetadataFetcher().fetchMetadata(for: url)
			try await LinkMetadataService(database: database).apply(metadata, toLinkID: linkID)
		} catch {
			appendLog("Metadata fetch failed for \(originalURL)")
		}
	}

	func requestDeleteGroup(_ group: SidebarGroupItem) {
		guard !group.isSpecial else {
			errorMessage = "Starred and Other cannot be deleted."
			return
		}
		undoBanner = UndoBanner(message: "Group deleted.", kind: .group(group))
		Task { await deleteGroup(group) }
	}

	func undoLastDelete() async {
		guard let undoBanner else { return }
		switch undoBanner.kind {
		case .link(let link):
			await restoreLink(link)
		case .group(let group):
			await restoreGroup(group)
		}
		self.undoBanner = nil
	}

	private func deleteLink(_ link: LinkListItem) async {
		guard let database else { return }
		do {
			try await database.writer.write { db in
				try DeletedURL(normalizedUrl: try URLNormalizer().normalize(originalURL: link.url), originalUrl: link.url).insert(db)
				try Link.deleteOne(db, key: link.id)
			}
			if selectedLinkID == link.id {
				selectedLinkID = nil
			}
			try await reloadContent()
		} catch {
			errorMessage = "Could not delete link: \(error)"
		}
	}

	private func deleteGroup(_ group: SidebarGroupItem) async {
		guard let database else { return }
		do {
			try await database.writer.write { db in
				_ = try FractalGroup.deleteOne(db, key: group.id)
			}
			try await reloadContent()
		} catch {
			errorMessage = "Could not delete group: \(error)"
		}
	}

	private func restoreLink(_ item: LinkListItem) async {
		guard let database else { return }
		do {
			let normalized = try URLNormalizer().normalize(originalURL: item.url)
			try await database.writer.write { db in
				try DeletedURL.deleteOne(db, key: normalized)
				try Link(
					id: item.id,
					originalUrl: item.url,
					normalizedUrl: normalized,
					title: item.title,
					description: item.description,
					thumbnail: item.thumbnail,
					isStarred: item.isStarred,
					lastVisitedAt: item.lastVisitedAt,
					visitCount: item.visitCount,
					manuallyAdded: true
				).insert(db)
			}
			selectedLinkID = item.id
			try await reloadContent()
		} catch {
			errorMessage = "Could not undo link deletion: \(error)"
		}
	}

	private func restoreGroup(_ item: SidebarGroupItem) async {
		guard let database else { return }
		do {
			try await database.writer.write { db in
				try FractalGroup(
					id: item.id,
					name: item.name,
					description: item.description,
					logic: item.logic,
					whitelist: item.whitelist,
					blacklist: item.blacklist,
					color: item.color,
					preferredBrowser: item.preferredBrowser,
					isSpecial: item.isSpecial,
					sortOrder: item.sortOrder
				).insert(db)
			}
			try await reloadContent()
		} catch {
			errorMessage = "Could not undo group deletion: \(error)"
		}
	}

	private func refreshBrowserDetection() {
		let locator = BrowserDataLocator(browserRoots: BrowserDataLocator.mergedBrowserRoots(customRoots: customRoots))
		installedBrowsers = Set(locator.installedBrowsers())
	}

	private func appendLog(_ message: String) {
		syncLog.append(SyncLogEntry(message: message))
	}

	private func defaultMarkdownExportDirectory() throws -> URL {
		let downloads = try FileManager.default.url(
			for: .downloadsDirectory,
			in: .userDomainMask,
			appropriateFor: nil,
			create: true
		)
		return downloads.appendingPathComponent("Fractal Lens Markdown Exports", isDirectory: true)
	}

	private func preferredBrowserForCurrentContext() -> SourceBrowser? {
		guard case .group(let groupID) = selectedTab,
			  let rawValue = groups.first(where: { $0.id == groupID })?.preferredBrowser else {
			return nil
		}
		return SourceBrowser(rawValue: rawValue)
	}

	private func open(_ url: URL, in browser: SourceBrowser) -> Bool {
		guard let appURL = browser.applicationURL else { return false }
		let configuration = NSWorkspace.OpenConfiguration()
		configuration.activates = true
		NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: configuration)
		return true
	}

	private func filtered(_ links: [LinkListItem]) -> [LinkListItem] {
		let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !query.isEmpty else { return links }
		return links.filter {
			$0.title.localizedCaseInsensitiveContains(query)
				|| $0.url.localizedCaseInsensitiveContains(query)
				|| ($0.description?.localizedCaseInsensitiveContains(query) ?? false)
				|| fuzzyContains(query.lowercased(), in: $0.title.lowercased())
				|| fuzzyContains(query.lowercased(), in: $0.url.lowercased())
				|| fuzzyContains(query.lowercased(), in: ($0.description ?? "").lowercased())
		}
	}

	private func fuzzyContains(_ query: String, in value: String) -> Bool {
		guard !query.isEmpty else { return true }
		var iterator = value.makeIterator()
		for character in query {
			var found = false
			while let candidate = iterator.next() {
				if candidate == character {
					found = true
					break
				}
			}
			if !found { return false }
		}
		return true
	}

	private func sort(_ links: [LinkListItem], forGroupID groupID: String?) -> [LinkListItem] {
		let option = groupID.flatMap { groupSortOptions[$0] } ?? .mostRecent
		let sorted: [LinkListItem] = switch option {
		case .mostRecent:
			links.sorted { ($0.lastVisitedAt ?? .distantPast) > ($1.lastVisitedAt ?? .distantPast) }
		case .oldest:
			links.sorted { ($0.lastVisitedAt ?? .distantFuture) < ($1.lastVisitedAt ?? .distantFuture) }
		case .titleAZ:
			links.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
		case .titleZA:
			links.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedDescending }
		case .mostVisited:
			links.sorted { $0.visitCount > $1.visitCount }
		}
		guard groupID != nil else { return sorted }
		let pinned = sorted
			.filter(\.isPinnedToTop)
			.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
		let unpinned = sorted.filter { !$0.isPinnedToTop }
		return pinned + unpinned
	}
}

struct LinkDraft {
	var id: String?
	var url = ""
	var title = ""
	var description = ""
	var thumbnail = ""
	var isStarred = false
	var groupIDs: Set<String> = []

	init() {}

	init(url: String) {
		self.url = url
	}

	init(request: URLSchemeAddRequest, groups: [SidebarGroupItem]) {
		url = request.url
		title = request.title
		description = request.description
		thumbnail = request.thumbnail
		isStarred = request.starred || request.groupName?.localizedCaseInsensitiveCompare("Starred") == .orderedSame
		if let groupName = request.groupName,
		   let group = groups.first(where: { $0.name.localizedCaseInsensitiveCompare(groupName) == .orderedSame }) {
			groupIDs = group.isSpecial ? [] : [group.id]
		} else if let other = groups.first(where: { $0.id == "group-other" || $0.name == "Other" }) {
			groupIDs = [other.id]
		}
	}

	init(item: LinkListItem) {
		id = item.id
		url = item.url
		title = item.title
		description = item.description ?? ""
		thumbnail = item.thumbnail ?? ""
		isStarred = item.isStarred
		groupIDs = Set(item.groupIDs)
	}
}

struct GroupDraft {
	var id = UUID().uuidString
	var name = ""
	var description = ""
	var logic = ""
	var whitelistRulesText = ""
	var blacklistRulesText = ""
	var color = "#4263eb"
	var preferredBrowser: String?

	init() {}

	init(item: SidebarGroupItem) {
		id = item.id
		name = item.name
		description = item.description ?? ""
		logic = item.logic ?? ""
		color = item.color
		whitelistRulesText = rulesText(from: item.whitelist)
		blacklistRulesText = rulesText(from: item.blacklist)
		preferredBrowser = item.preferredBrowser
	}
}

private struct CurrentViewJSONExport: Codable {
	var exportedAt: Date
	var viewID: String
	var viewTitle: String
	var count: Int
	var links: [CurrentViewJSONLink]
}

private struct CurrentViewJSONLink: Codable {
	var id: String
	var title: String
	var url: String
	var description: String?
	var thumbnail: String?
	var lastVisitedAt: Date?
	var visitCount: Int
	var isStarred: Bool
	var isPinnedToTop: Bool
	var groupIDs: [String]
	var groupNames: [String]
	var groupColors: [String]

	init(_ item: LinkListItem) {
		id = item.id
		title = item.title
		url = item.url
		description = item.description
		thumbnail = item.thumbnail
		lastVisitedAt = item.lastVisitedAt
		visitCount = item.visitCount
		isStarred = item.isStarred
		isPinnedToTop = item.isPinnedToTop
		groupIDs = item.groupIDs
		groupNames = item.groupNames
		groupColors = item.groupColors
	}
}

private func rulesText(from json: String) -> String {
	guard let data = json.data(using: .utf8),
		  let rules = try? JSONDecoder().decode([GroupRule].self, from: data) else {
		return ""
	}
	return rules.map { "\($0.kind.rawValue) \($0.target.rawValue) \($0.value)" }.joined(separator: "\n")
}

private func rulesJSON(from text: String) throws -> String {
	let lines = text.components(separatedBy: .newlines)
	let rules = lines.compactMap { line -> GroupRule? in
		let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return nil }
		let parts = trimmed.split(separator: " ", maxSplits: 2).map(String.init)
		guard parts.count == 3,
			  let kind = RuleKind(rawValue: parts[0]),
			  let target = RuleTarget(rawValue: parts[1]) else {
			return nil
		}
		return GroupRule(kind: kind, value: parts[2], target: target)
	}
	let encoder = JSONEncoder()
	encoder.outputFormatting = [.sortedKeys]
	return try String(decoding: encoder.encode(rules), as: UTF8.self)
}

private extension SourceBrowser {
	var bundleIdentifier: String {
		switch self {
		case .chrome:
			"com.google.Chrome"
		case .brave:
			"com.brave.Browser"
		case .helium:
			"net.imput.helium"
		}
	}

	var applicationURL: URL? {
		NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier)
	}
}
