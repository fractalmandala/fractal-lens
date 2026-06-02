import Foundation
import GRDB

public enum BrowserImportError: Error, Equatable, CustomStringConvertible {
	case browserRootMissing(SourceBrowser, String)
	case noProfilesFound(SourceBrowser, String)
	case unableToCopyBrowserData(String)
	case invalidBookmarkFile(String)

	public var description: String {
		switch self {
		case .browserRootMissing(let browser, let path):
			return "\(browser.rawValue) data folder was not found at \(path). Choose the browser folder or grant Full Disk Access."
		case .noProfilesFound(let browser, let path):
			return "No \(browser.rawValue) profiles with History or Bookmarks were found under \(path)."
		case .unableToCopyBrowserData(let path):
			return "Could not copy browser data from \(path). Quit the browser, grant Full Disk Access, and retry."
		case .invalidBookmarkFile(let path):
			return "Could not read Chromium bookmarks from \(path)."
		}
	}
}

public struct BrowserProfile: Equatable, Sendable {
	public var browser: SourceBrowser
	public var profileDirectory: URL
	public var historyFile: URL?
	public var bookmarksFile: URL?

	public init(browser: SourceBrowser, profileDirectory: URL, historyFile: URL?, bookmarksFile: URL?) {
		self.browser = browser
		self.profileDirectory = profileDirectory
		self.historyFile = historyFile
		self.bookmarksFile = bookmarksFile
	}
}

public struct BrowserDataLocator: @unchecked Sendable {
	public var browserRoots: [SourceBrowser: URL]
	public var fileManager: FileManager

	public init(browserRoots: [SourceBrowser: URL]? = nil, fileManager: FileManager = .default) {
		self.fileManager = fileManager
		self.browserRoots = browserRoots ?? Self.defaultBrowserRoots(fileManager: fileManager)
	}

	public static func defaultBrowserRoots(fileManager: FileManager = .default) -> [SourceBrowser: URL] {
		let home = fileManager.homeDirectoryForCurrentUser
		return [
			.chrome: home.appendingPathComponent("Library/Application Support/Google/Chrome"),
			.brave: home.appendingPathComponent("Library/Application Support/BraveSoftware/Brave-Browser"),
			.helium: home.appendingPathComponent("Library/Application Support/net.imput.helium")
		]
	}

	public static func mergedBrowserRoots(
		customRoots: [SourceBrowser: URL],
		fileManager: FileManager = .default
	) -> [SourceBrowser: URL] {
		var roots = defaultBrowserRoots(fileManager: fileManager)
		for (browser, url) in customRoots {
			roots[browser] = url
		}
		return roots
	}

	public static func browserRoot(
		for selection: URL,
		browser: SourceBrowser,
		fileManager: FileManager = .default
	) -> URL {
		if selection.pathExtension.lowercased() != "app" {
			return selection
		}

		if let bundle = Bundle(url: selection),
		   let bundleID = bundle.bundleIdentifier {
			switch bundleID {
			case "com.google.Chrome":
				return defaultBrowserRoots(fileManager: fileManager)[.chrome] ?? selection
			case "com.brave.Browser":
				return defaultBrowserRoots(fileManager: fileManager)[.brave] ?? selection
			case "net.imput.helium":
				return defaultBrowserRoots(fileManager: fileManager)[.helium] ?? selection
			default:
				break
			}
		}

		return defaultBrowserRoots(fileManager: fileManager)[browser] ?? selection
	}

	public func installedBrowsers() -> [SourceBrowser] {
		SourceBrowser.allCases.filter { browser in
			guard let root = browserRoots[browser] else { return false }
			var isDirectory: ObjCBool = false
			return fileManager.fileExists(atPath: root.path, isDirectory: &isDirectory) && isDirectory.boolValue
		}
	}

	public func profiles(for browser: SourceBrowser) throws -> [BrowserProfile] {
		guard let root = browserRoots[browser] else {
			throw BrowserImportError.browserRootMissing(browser, "")
		}
		var isDirectory: ObjCBool = false
		guard fileManager.fileExists(atPath: root.path, isDirectory: &isDirectory), isDirectory.boolValue else {
			throw BrowserImportError.browserRootMissing(browser, root.path)
		}

		let children = try fileManager.contentsOfDirectory(
			at: root,
			includingPropertiesForKeys: [.isDirectoryKey],
			options: [.skipsHiddenFiles]
		)

		let candidates = ([root] + children).filter { url in
			(url.lastPathComponent == "Default")
				|| url.lastPathComponent.hasPrefix("Profile ")
				|| fileManager.fileExists(atPath: url.appendingPathComponent("History").path)
				|| fileManager.fileExists(atPath: url.appendingPathComponent("Bookmarks").path)
		}

		let profiles = candidates.compactMap { directory -> BrowserProfile? in
			let history = directory.appendingPathComponent("History")
			let bookmarks = directory.appendingPathComponent("Bookmarks")
			let historyFile = fileManager.fileExists(atPath: history.path) ? history : nil
			let bookmarksFile = fileManager.fileExists(atPath: bookmarks.path) ? bookmarks : nil
			guard historyFile != nil || bookmarksFile != nil else { return nil }
			return BrowserProfile(
				browser: browser,
				profileDirectory: directory,
				historyFile: historyFile,
				bookmarksFile: bookmarksFile
			)
		}
		.sorted { $0.profileDirectory.path < $1.profileDirectory.path }

		guard !profiles.isEmpty else {
			throw BrowserImportError.noProfilesFound(browser, root.path)
		}
		return profiles
	}
}

public struct BrowserSyncProgress: Equatable, Sendable {
	public var browser: SourceBrowser
	public var importedCount: Int
	public var totalCount: Int?
	public var message: String

	public init(browser: SourceBrowser, importedCount: Int, totalCount: Int? = nil, message: String) {
		self.browser = browser
		self.importedCount = importedCount
		self.totalCount = totalCount
		self.message = message
	}
}

public enum MetadataEnrichmentMode: Sendable {
	case inline
	case background
}

public struct BrowserImportService: BrowserImporting, @unchecked Sendable {
	private let database: FractalLensDatabase
	private let locator: BrowserDataLocator
	private let normalizer: URLNormalizing
	private let fileManager: FileManager
	private let metadataFetcher: (any MetadataFetching)?
	private let metadataEnrichmentMode: MetadataEnrichmentMode
	private let classifier: (any Classifying)?
	private let progress: (@Sendable (BrowserSyncProgress) -> Void)?

	public init(
		database: FractalLensDatabase,
		locator: BrowserDataLocator = BrowserDataLocator(),
		normalizer: URLNormalizing = URLNormalizer(),
		fileManager: FileManager = .default,
		metadataFetcher: (any MetadataFetching)? = nil,
		metadataEnrichmentMode: MetadataEnrichmentMode = .inline,
		classifier: (any Classifying)? = nil,
		progress: (@Sendable (BrowserSyncProgress) -> Void)? = nil
	) {
		self.database = database
		self.locator = locator
		self.normalizer = normalizer
		self.fileManager = fileManager
		self.metadataFetcher = metadataFetcher
		self.metadataEnrichmentMode = metadataEnrichmentMode
		self.classifier = classifier
		self.progress = progress
	}

	public func sync(_ request: BrowserSyncRequest) async throws -> SyncRun {
		let syncID = UUID().uuidString
		let startedAt = Date()
		try await database.writer.write { db in
			try SyncRun(
				id: syncID,
				startedAt: startedAt,
				status: SyncRunStatus.running.rawValue,
				browser: request.browsers.map(\.rawValue).joined(separator: ",")
			).insert(db)
		}

		var importedCount = 0
		do {
			for browser in request.browsers {
				try Task.checkCancellation()
				let remainingLimit = request.maxRecords.map { Swift.max(0, $0 - importedCount) }
				guard remainingLimit != 0 else { break }
				importedCount += try await sync(
					browser: browser,
					includeHistory: request.includeHistory,
					maxRecords: remainingLimit,
					timeRange: request.timeRange
				)
				progress?(BrowserSyncProgress(browser: browser, importedCount: importedCount, message: "Imported \(browser.rawValue)"))
			}

			let completed = SyncRun(
				id: syncID,
				startedAt: startedAt,
				finishedAt: Date(),
				status: SyncRunStatus.succeeded.rawValue,
				browser: request.browsers.map(\.rawValue).joined(separator: ","),
				importedCount: importedCount
			)
			try await database.writer.write { db in
				try completed.save(db)
			}
			return completed
		} catch is CancellationError {
			let cancelled = SyncRun(
				id: syncID,
				startedAt: startedAt,
				finishedAt: Date(),
				status: SyncRunStatus.cancelled.rawValue,
				browser: request.browsers.map(\.rawValue).joined(separator: ","),
				importedCount: importedCount
			)
			try await database.writer.write { db in
				try cancelled.save(db)
			}
			return cancelled
		} catch {
			let failed = SyncRun(
				id: syncID,
				startedAt: startedAt,
				finishedAt: Date(),
				status: SyncRunStatus.failed.rawValue,
				browser: request.browsers.map(\.rawValue).joined(separator: ","),
				importedCount: importedCount,
				errorMessage: String(describing: error)
			)
			try await database.writer.write { db in
				try failed.save(db)
			}
			throw error
		}
	}

	private func sync(
		browser: SourceBrowser,
		includeHistory: Bool,
		maxRecords: Int?,
		timeRange: BrowserSyncTimeRange
	) async throws -> Int {
		let profiles = try locator.profiles(for: browser)
		let activeKinds: Set<SourceKind> = includeHistory ? [.history, .bookmark] : [.bookmark]
		var activeLinkIDsByKind: [SourceKind: Set<String>] = [:]
		var importedCount = 0
		let now = Date()
		let tempRoot = fileManager.temporaryDirectory
			.appendingPathComponent("FractalLensBrowserImport-\(UUID().uuidString)", isDirectory: true)
		try fileManager.createDirectory(at: tempRoot, withIntermediateDirectories: true)
		defer { try? fileManager.removeItem(at: tempRoot) }

		try await database.writer.write { db in
			try prepareBrowserSync(browser: browser, activeKinds: activeKinds, timeRange: timeRange, now: now, db: db)
		}

		for profile in profiles {
			try Task.checkCancellation()
			let copied = try copyProfile(profile, to: tempRoot)
			var profileRecords: [ImportedBrowserRecord] = []
			if includeHistory, let historyFile = copied.historyFile {
				profileRecords += try ChromiumHistoryReader().read(file: historyFile, browser: browser)
			}
			if let bookmarksFile = copied.bookmarksFile {
				profileRecords += try ChromiumBookmarksReader().read(file: bookmarksFile, browser: browser)
			}
			profileRecords = profileRecords.filter { timeRange.contains($0.timestamp, now: now) }
			if let maxRecords {
				let remaining = Swift.max(0, maxRecords - importedCount)
				profileRecords = Array(profileRecords.prefix(remaining))
			}
			let profileTotalCount = profileRecords.count
			progress?(
				BrowserSyncProgress(
					browser: browser,
					importedCount: importedCount,
					totalCount: profileTotalCount,
					message: "Found \(profileTotalCount) \(browser.rawValue) records"
				)
			)

			for batch in profileRecords.chunked(into: 500) {
				if let maxRecords, importedCount >= maxRecords { break }
				try Task.checkCancellation()
				let result = try await database.writer.write { db in
					try applyBatch(records: batch, db: db)
				}
				importedCount += result.importedCount
				for (kind, ids) in result.activeLinkIDsByKind {
					activeLinkIDsByKind[kind, default: []].formUnion(ids)
				}
				progress?(
					BrowserSyncProgress(
						browser: browser,
						importedCount: importedCount,
						totalCount: profileTotalCount,
						message: "Imported \(importedCount) of \(profileTotalCount) \(browser.rawValue) records"
					)
				)
				try await enrichImportedLinks(
					result.linkURLs,
					browser: browser,
					mode: metadataEnrichmentMode
				)
			}
		}

		let finalActiveLinkIDsByKind = activeLinkIDsByKind
		try await database.writer.write { db in
			try finishBrowserSync(
				activeLinkIDsByKind: finalActiveLinkIDsByKind,
				browser: browser,
				activeKinds: activeKinds,
				timeRange: timeRange,
				db: db
			)
		}
		try await classifier?.reclassify(ReclassificationRequest())
		return importedCount
	}

	private func enrichImportedLinks(
		_ linkURLs: [String: String],
		browser: SourceBrowser,
		mode: MetadataEnrichmentMode
	) async throws {
		guard metadataFetcher != nil, !linkURLs.isEmpty else { return }
		switch mode {
		case .inline:
			try await runMetadataEnrichment(linkURLs, browser: browser)
		case .background:
			Task.detached {
				try await runMetadataEnrichment(linkURLs, browser: browser)
			}
		}
	}

	private func runMetadataEnrichment(_ linkURLs: [String: String], browser: SourceBrowser) async throws {
		guard let metadataFetcher else { return }
		let metadataService = LinkMetadataService(database: database)
		var enrichedCount = 0
		var failureCount = 0
		progress?(
			BrowserSyncProgress(
				browser: browser,
				importedCount: 0,
				totalCount: linkURLs.count,
				message: "Fetching metadata for \(linkURLs.count) link\(linkURLs.count == 1 ? "" : "s")"
			)
		)
		for (linkID, urlString) in linkURLs {
			try Task.checkCancellation()
			guard let url = URL(string: urlString) else { continue }
			do {
				let metadata = try await metadataFetcher.fetchMetadata(for: url)
				try await metadataService.apply(metadata, toLinkID: linkID)
				enrichedCount += 1
			} catch {
				failureCount += 1
				continue
			}
		}
		progress?(
			BrowserSyncProgress(
				browser: browser,
				importedCount: enrichedCount,
				totalCount: linkURLs.count,
				message: "Fetched metadata for \(enrichedCount) link\(enrichedCount == 1 ? "" : "s")\(failureCount > 0 ? "; \(failureCount) failed" : "")"
			)
		)
	}

	private func copyProfile(_ profile: BrowserProfile, to tempRoot: URL) throws -> BrowserProfile {
		let destination = tempRoot.appendingPathComponent(UUID().uuidString, isDirectory: true)
		try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)

		func copy(_ source: URL?, named name: String) throws -> URL? {
			guard let source else { return nil }
			let target = destination.appendingPathComponent(name)
			do {
				try fileManager.copyItem(at: source, to: target)
				return target
			} catch {
				throw BrowserImportError.unableToCopyBrowserData(source.path)
			}
		}

		return BrowserProfile(
			browser: profile.browser,
			profileDirectory: destination,
			historyFile: try copy(profile.historyFile, named: "History"),
			bookmarksFile: try copy(profile.bookmarksFile, named: "Bookmarks")
		)
	}

	private func prepareBrowserSync(
		browser: SourceBrowser,
		activeKinds: Set<SourceKind>,
		timeRange: BrowserSyncTimeRange,
		now: Date,
		db: Database
	) throws {
		for kind in activeKinds {
			if let range = timeRange.dateRange(now: now) {
				try db.execute(
					sql: "DELETE FROM link_visits WHERE sourceBrowser = ? AND sourceKind = ? AND visitedAt >= ? AND visitedAt <= ?",
					arguments: [browser.rawValue, kind.rawValue, range.lowerBound, range.upperBound]
				)
			} else {
				try db.execute(
					sql: "DELETE FROM link_visits WHERE sourceBrowser = ? AND sourceKind = ?",
					arguments: [browser.rawValue, kind.rawValue]
				)
			}
		}
	}

	private func applyBatch(
		records: [ImportedBrowserRecord],
		db: Database
	) throws -> BrowserImportBatchResult {
		var activeLinkIDsByKind: [SourceKind: Set<String>] = [:]
		var linkURLs: [String: String] = [:]
		var importedCount = 0

		for rawRecord in records {
			guard let record = preparedRecordForImport(rawRecord) else {
				continue
			}
			let normalized = try normalizer.normalize(originalURL: record.url)
			if try DeletedURL.fetchOne(db, key: normalized) != nil {
				continue
			}

			let linkID = try upsertLink(record: record, normalized: normalized, db: db)
			linkURLs[linkID] = record.url
			activeLinkIDsByKind[record.sourceKind, default: []].insert(linkID)
			try upsertBrowserSource(linkID: linkID, record: record, db: db)
			if record.sourceKind == .history || record.sourceKind == .bookmark {
				try insertVisit(linkID: linkID, record: record, db: db)
			}
			try refreshLinkAggregates(linkID: linkID, db: db)
			importedCount += 1
		}

		return BrowserImportBatchResult(
			importedCount: importedCount,
			activeLinkIDsByKind: activeLinkIDsByKind,
			linkURLs: linkURLs
		)
	}

	private func finishBrowserSync(
		activeLinkIDsByKind: [SourceKind: Set<String>],
		browser: SourceBrowser,
		activeKinds: Set<SourceKind>,
		timeRange: BrowserSyncTimeRange,
		db: Database
	) throws {
		guard timeRange == .total else { return }
		for kind in activeKinds {
			try cleanupMissingBrowserSources(
				activeLinkIDs: activeLinkIDsByKind[kind, default: []],
				browser: browser,
				sourceKind: kind,
				db: db
			)
		}

		try deleteOrphanImportedLinks(db: db)
	}

	private func upsertLink(record: ImportedBrowserRecord, normalized: String, db: Database) throws -> String {
		let now = Date()
		if var existing = try Link
			.filter(Column("normalizedUrl") == normalized)
			.fetchOne(db) {
			let existingDate = existing.lastVisitedAt ?? existing.firstVisitedAt ?? Date.distantPast
			if !existing.titleUserEdited, !record.title.isEmpty, record.timestamp >= existingDate {
				existing.title = record.title
			}
			if !existing.thumbnailUserEdited,
			   (existing.thumbnail ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
			   let youtubeThumbnail = YouTubeThumbnailResolver.thumbnailURLString(for: normalized) {
				existing.thumbnail = youtubeThumbnail
			}
			existing.originalUrl = existing.originalUrl.isEmpty ? record.url : existing.originalUrl
			existing.updatedAt = now
			existing.sourceBrowsers = try mergedSourceBrowsers(existing.sourceBrowsers, adding: record.browser)
			try existing.update(db)
			return existing.id
		}

		let link = Link(
			originalUrl: record.url,
			normalizedUrl: normalized,
			title: record.title,
			thumbnail: YouTubeThumbnailResolver.thumbnailURLString(for: normalized),
			sourceBrowsers: try mergedSourceBrowsers("[]", adding: record.browser),
			createdAt: now,
			updatedAt: now
		)
		try link.insert(db)
		return link.id
	}

	private func upsertBrowserSource(linkID: String, record: ImportedBrowserRecord, db: Database) throws {
		try db.execute(
			sql: """
			INSERT INTO browser_sources (linkId, browser, sourceKind, firstSeenAt, lastSeenAt)
			VALUES (?, ?, ?, ?, ?)
			ON CONFLICT(linkId, browser, sourceKind) DO UPDATE SET lastSeenAt = excluded.lastSeenAt
			""",
			arguments: [linkID, record.browser.rawValue, record.sourceKind.rawValue, record.timestamp, record.timestamp]
		)
	}

	private func insertVisit(linkID: String, record: ImportedBrowserRecord, db: Database) throws {
		let visit = LinkVisit(
			linkId: linkID,
			visitedAt: record.timestamp,
			sourceBrowser: record.browser.rawValue,
			sourceKind: record.sourceKind.rawValue,
			sourceVisitId: record.sourceID
		)
		try visit.insert(db)
	}

	private func cleanupMissingBrowserSources(
		activeLinkIDs: Set<String>,
		browser: SourceBrowser,
		sourceKind: SourceKind,
		db: Database
	) throws {
		let existingRows = try Row.fetchAll(
			db,
			sql: "SELECT linkId FROM browser_sources WHERE browser = ? AND sourceKind = ?",
			arguments: [browser.rawValue, sourceKind.rawValue]
		)
		for row in existingRows {
			let linkID: String = row["linkId"]
			if !activeLinkIDs.contains(linkID) {
				try db.execute(
					sql: "DELETE FROM browser_sources WHERE linkId = ? AND browser = ? AND sourceKind = ?",
					arguments: [linkID, browser.rawValue, sourceKind.rawValue]
				)
				try db.execute(
					sql: "DELETE FROM link_visits WHERE linkId = ? AND sourceBrowser = ? AND sourceKind = ?",
					arguments: [linkID, browser.rawValue, sourceKind.rawValue]
				)
				try refreshLinkAggregates(linkID: linkID, db: db)
				try refreshSourceBrowsers(linkID: linkID, db: db)
			}
		}
	}

	private func deleteOrphanImportedLinks(db: Database) throws {
		let orphanRows = try Row.fetchAll(
			db,
			sql: """
			SELECT links.id
			FROM links
			LEFT JOIN browser_sources ON browser_sources.linkId = links.id
			WHERE links.manuallyAdded = 0
			GROUP BY links.id
			HAVING COUNT(browser_sources.linkId) = 0
			"""
		)

		for row in orphanRows {
			let linkID: String = row["id"]
			try db.execute(sql: "DELETE FROM links WHERE id = ?", arguments: [linkID])
		}
	}

	private func refreshSourceBrowsers(linkID: String, db: Database) throws {
		let browsers = try String.fetchAll(
			db,
			sql: "SELECT DISTINCT browser FROM browser_sources WHERE linkId = ? ORDER BY browser",
			arguments: [linkID]
		)
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
		let json = try String(decoding: encoder.encode(browsers), as: UTF8.self)
		try db.execute(
			sql: "UPDATE links SET sourceBrowsers = ?, updatedAt = ? WHERE id = ?",
			arguments: [json, Date(), linkID]
		)
	}

	private func refreshLinkAggregates(linkID: String, db: Database) throws {
		let row = try Row.fetchOne(
			db,
			sql: """
			SELECT MIN(visitedAt) AS firstVisitedAt, MAX(visitedAt) AS lastVisitedAt, COUNT(*) AS visitCount
			FROM link_visits
			WHERE linkId = ?
			""",
			arguments: [linkID]
		)
		let firstVisitedAt: Date? = row?["firstVisitedAt"]
		let lastVisitedAt: Date? = row?["lastVisitedAt"]
		let visitCount: Int = row?["visitCount"] ?? 0
		try db.execute(
			sql: "UPDATE links SET firstVisitedAt = ?, lastVisitedAt = ?, visitCount = ?, updatedAt = ? WHERE id = ?",
			arguments: [firstVisitedAt, lastVisitedAt, visitCount, Date(), linkID]
		)
	}

	private func mergedSourceBrowsers(_ json: String, adding browser: SourceBrowser) throws -> String {
		let decoder = JSONDecoder()
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
		var browsers = (try? decoder.decode([String].self, from: Data(json.utf8))) ?? []
		if !browsers.contains(browser.rawValue) {
			browsers.append(browser.rawValue)
		}
		browsers.sort()
		return try String(decoding: encoder.encode(browsers), as: UTF8.self)
	}

	private func preparedRecordForImport(_ record: ImportedBrowserRecord) -> ImportedBrowserRecord? {
		guard isGoogleSearchURL(record.url) else {
			return record
		}
		let searchQuery = googleSearchQueryValue(in: record.url)
		guard !searchQuery.isEmpty else {
			return nil
		}
		var prepared = record
		prepared.title = searchQuery
		return prepared
	}

	private func isGoogleSearchURL(_ urlString: String) -> Bool {
		guard let components = URLComponents(string: urlString),
		      let host = components.host?.lowercased(),
		      (host == "google.com" || host.hasSuffix(".google.com")),
		      components.path == "/search" else {
			return false
		}
		return true
	}

	private func googleSearchQueryValue(in urlString: String) -> String {
		guard let components = URLComponents(string: urlString) else { return "" }
		return (components.queryItems?.first { $0.name == "q" }?.value ?? "")
			.trimmingCharacters(in: .whitespacesAndNewlines)
	}
}

private struct BrowserImportBatchResult: Sendable {
	var importedCount: Int
	var activeLinkIDsByKind: [SourceKind: Set<String>]
	var linkURLs: [String: String]
}

private extension Array {
	func chunked(into size: Int) -> [[Element]] {
		guard size > 0 else { return [self] }
		return stride(from: 0, to: count, by: size).map {
			Array(self[$0..<Swift.min($0 + size, count)])
		}
	}
}

public struct ImportedBrowserRecord: Equatable, Sendable {
	public var url: String
	public var title: String
	public var timestamp: Date
	public var browser: SourceBrowser
	public var sourceKind: SourceKind
	public var sourceID: String?

	public init(url: String, title: String, timestamp: Date, browser: SourceBrowser, sourceKind: SourceKind, sourceID: String? = nil) {
		self.url = url
		self.title = title
		self.timestamp = timestamp
		self.browser = browser
		self.sourceKind = sourceKind
		self.sourceID = sourceID
	}
}

public struct ChromiumHistoryReader {
	public init() {}

	public func read(file: URL, browser: SourceBrowser) throws -> [ImportedBrowserRecord] {
		let queue = try DatabaseQueue(path: file.path)
		return try queue.read { db in
			let hasVisits = try db.tableExists("visits")
			let rows: [Row]
			if hasVisits {
				rows = try Row.fetchAll(
					db,
					sql: """
					SELECT visits.id AS visit_id, urls.url, urls.title, visits.visit_time
					FROM visits
					JOIN urls ON urls.id = visits.url
					WHERE urls.url IS NOT NULL AND urls.url != ''
					ORDER BY visits.visit_time ASC
					"""
				)
			} else {
				rows = try Row.fetchAll(
					db,
					sql: """
					SELECT urls.id AS url_id, urls.url, urls.title, urls.last_visit_time
					FROM urls
					WHERE urls.url IS NOT NULL AND urls.url != ''
					"""
				)
			}

			return rows.compactMap { row in
				let url: String = row["url"]
				guard url.hasPrefix("http://") || url.hasPrefix("https://") else { return nil }
				let title: String = row["title"] ?? ""
				let rawTime: Int64 = hasVisits ? (row["visit_time"] ?? 0) : (row["last_visit_time"] ?? 0)
				let timestamp = chromiumTimestampToDate(rawTime) ?? Date(timeIntervalSince1970: 0)
				let rawID: Int64? = hasVisits ? row["visit_id"] : row["url_id"]
				let sourceID = "history:\(rawID ?? 0)"
				return ImportedBrowserRecord(
					url: url,
					title: title,
					timestamp: timestamp,
					browser: browser,
					sourceKind: .history,
					sourceID: sourceID
				)
			}
		}
	}
}

public struct ChromiumBookmarksReader {
	public init() {}

	public func read(file: URL, browser: SourceBrowser) throws -> [ImportedBrowserRecord] {
		let data = try Data(contentsOf: file)
		let root = try JSONDecoder().decode(ChromiumBookmarkRoot.self, from: data)
		var records: [ImportedBrowserRecord] = []
		for node in root.roots.allNodes {
			collect(node, browser: browser, records: &records)
		}
		return records
	}

	private func collect(_ node: ChromiumBookmarkNode, browser: SourceBrowser, records: inout [ImportedBrowserRecord]) {
		if node.type == "url", let url = node.url {
			let timestamp = chromiumTimestampToDate(Int64(node.dateAdded ?? "") ?? 0) ?? Date(timeIntervalSince1970: 0)
			records.append(
				ImportedBrowserRecord(
					url: url,
					title: node.name ?? "",
					timestamp: timestamp,
					browser: browser,
					sourceKind: .bookmark,
					sourceID: node.id.map { "bookmark:\($0)" }
				)
			)
		}
		for child in node.children ?? [] {
			collect(child, browser: browser, records: &records)
		}
	}
}

private struct ChromiumBookmarkRoot: Decodable {
	var roots: ChromiumBookmarkRoots
}

private struct ChromiumBookmarkRoots: Decodable {
	var bookmarkBar: ChromiumBookmarkNode?
	var other: ChromiumBookmarkNode?
	var synced: ChromiumBookmarkNode?

	enum CodingKeys: String, CodingKey {
		case bookmarkBar = "bookmark_bar"
		case other
		case synced
	}

	var allNodes: [ChromiumBookmarkNode] {
		[bookmarkBar, other, synced].compactMap { $0 }
	}
}

private struct ChromiumBookmarkNode: Decodable {
	var id: String?
	var name: String?
	var type: String?
	var url: String?
	var dateAdded: String?
	var children: [ChromiumBookmarkNode]?

	enum CodingKeys: String, CodingKey {
		case id
		case name
		case type
		case url
		case dateAdded = "date_added"
		case children
	}
}

private func chromiumTimestampToDate(_ value: Int64) -> Date? {
	guard value > 0 else { return nil }
	let seconds = Double(value) / 1_000_000 - 11_644_473_600
	return Date(timeIntervalSince1970: seconds)
}
