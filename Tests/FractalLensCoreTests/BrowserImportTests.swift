import FractalLensCore
import GRDB
import XCTest

final class BrowserImportTests: XCTestCase {
	func testDetectsProfilesAndImportsHistoryAndBookmarksFromTempCopies() async throws {
		let fixture = try BrowserFixture()
		try fixture.writeHistory(urls: [
			(id: 1, url: "http://example.com/page?utm_source=x", title: "Example Page"),
			(id: 2, url: "https://github.com/fractal/lens#readme", title: "Repo")
		])
		try fixture.writeBookmarks(urls: [
			(id: "10", url: "https://youtu.be/abc123?fbclid=1", title: "Video")
		])

		let database = try FractalLensDatabase(inMemory: true)
		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot])
		)

		let result = try await service.sync(BrowserSyncRequest(browsers: [.chrome], includeHistory: true))
		XCTAssertEqual(result.status, SyncRunStatus.succeeded.rawValue)
		XCTAssertEqual(result.importedCount, 3)

		let snapshot = try await database.writer.read { db in
			(
				try Link.order(Column("normalizedUrl")).fetchAll(db),
				try LinkVisit.fetchCount(db),
				try BrowserSource.fetchCount(db)
			)
		}

		XCTAssertEqual(snapshot.0.map(\.normalizedUrl), [
			"https://example.com/page",
			"https://github.com/fractal/lens",
			"https://www.youtube.com/watch?v=abc123"
		])
		XCTAssertEqual(snapshot.1, 3)
		XCTAssertEqual(snapshot.2, 3)
		XCTAssertTrue(snapshot.0.allSatisfy { !$0.sourceBrowsers.contains("Default") })
	}

	func testImportsGoogleSearchQueryTitlesSkipsBlankQueriesAndDerivesYouTubeThumbnails() async throws {
		let fixture = try BrowserFixture()
		try fixture.writeHistory(urls: [
			(id: 1, url: "https://www.google.com/search?q=swiftui%20modal&oq=swiftui", title: "Google Search"),
			(id: 2, url: "https://www.google.com/search?q=&sourceid=chrome&ie=UTF-8", title: "Blank Search"),
			(id: 3, url: "https://youtube.com/watch?v=abc123", title: "Video")
		])

		let database = try FractalLensDatabase(inMemory: true)
		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot])
		)

		let result = try await service.sync(BrowserSyncRequest(browsers: [.chrome], includeHistory: true))
		let links = try await database.writer.read { db in
			try Link.order(Column("normalizedUrl")).fetchAll(db)
		}

		XCTAssertEqual(result.importedCount, 2)
		XCTAssertEqual(links.map(\.normalizedUrl), [
			"https://www.google.com/search?oq=swiftui&q=swiftui%20modal",
			"https://www.youtube.com/watch?v=abc123"
		])
		XCTAssertEqual(links.first { $0.normalizedUrl.contains("google.com/search") }?.title, "swiftui modal")
		XCTAssertEqual(links.first { $0.normalizedUrl.contains("youtube.com/watch") }?.thumbnail, "https://img.youtube.com/vi/abc123/hqdefault.jpg")
	}

	func testDetectsSupportedBrowsersAndImportsAllProfilesWithoutStoringProfileNames() async throws {
		let fixture = try BrowserFixture()
		let secondProfile = try fixture.createProfile(named: "Profile 1")
		try fixture.writeHistory(urls: [
			(id: 1, url: "https://default.example", title: "Default")
		])
		try fixture.writeHistory(urls: [
			(id: 2, url: "https://profile.example", title: "Profile")
		], profile: secondProfile)

		let locator = BrowserDataLocator(browserRoots: [
			.chrome: fixture.browserRoot,
			.brave: fixture.root.appendingPathComponent("Missing-Brave"),
			.helium: fixture.root.appendingPathComponent("Missing-Helium")
		])
		XCTAssertEqual(locator.installedBrowsers(), [.chrome])
		XCTAssertEqual(try locator.profiles(for: .chrome).count, 2)

		let database = try FractalLensDatabase(inMemory: true)
		let service = BrowserImportService(database: database, locator: locator)
		_ = try await service.sync(BrowserSyncRequest(browsers: [.chrome], includeHistory: true))

		let links = try await database.writer.read { db in
			try Link.order(Column("normalizedUrl")).fetchAll(db)
		}
		XCTAssertEqual(links.map(\.normalizedUrl), ["https://default.example", "https://profile.example"])
		XCTAssertTrue(links.allSatisfy { !$0.sourceBrowsers.contains("Profile") && !$0.sourceBrowsers.contains("Default") })
	}

	func testDefaultHeliumRootUsesBundleIdentifierApplicationSupportFolder() {
		let roots = BrowserDataLocator.defaultBrowserRoots()
		XCTAssertTrue(roots[.helium]?.path.hasSuffix("Library/Application Support/net.imput.helium") == true)
	}

	func testMergesCustomBrowserRootsOverDefaults() throws {
		let custom = URL(fileURLWithPath: "/tmp/custom-helium")
		let roots = BrowserDataLocator.mergedBrowserRoots(customRoots: [.helium: custom])
		XCTAssertEqual(roots[.helium], custom)
		XCTAssertTrue(roots[.chrome]?.path.hasSuffix("Library/Application Support/Google/Chrome") == true)
		XCTAssertTrue(roots[.brave]?.path.hasSuffix("Library/Application Support/BraveSoftware/Brave-Browser") == true)
	}

	func testApplicationBundleSelectionResolvesToBrowserDataRoot() throws {
		let fixture = try BrowserFixture()
		let app = try fixture.writeFakeApplication(named: "Helium.app", bundleIdentifier: "net.imput.helium")

		let resolved = BrowserDataLocator.browserRoot(for: app, browser: .helium)

		XCTAssertTrue(resolved.path.hasSuffix("Library/Application Support/net.imput.helium"))
	}


	func testBookmarkOnlyModeSkipsHistory() async throws {
		let fixture = try BrowserFixture()
		try fixture.writeHistory(urls: [
			(id: 1, url: "https://history.example", title: "History")
		])
		try fixture.writeBookmarks(urls: [
			(id: "10", url: "https://bookmark.example", title: "Bookmark")
		])

		let database = try FractalLensDatabase(inMemory: true)
		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot])
		)

		_ = try await service.sync(BrowserSyncRequest(browsers: [.chrome], includeHistory: false))

		let links = try await database.writer.read { db in
			try Link.fetchAll(db)
		}
		XCTAssertEqual(links.map(\.normalizedUrl), ["https://bookmark.example"])
	}

	func testTombstonedURLDoesNotReimportAndManualReaddCanClearTombstone() async throws {
		let fixture = try BrowserFixture()
		try fixture.writeHistory(urls: [
			(id: 1, url: "https://deleted.example/?utm_source=x", title: "Deleted")
		])

		let database = try FractalLensDatabase(inMemory: true)
		try await database.writer.write { db in
			try DeletedURL(normalizedUrl: "https://deleted.example").insert(db)
		}

		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot])
		)
		_ = try await service.sync(BrowserSyncRequest(browsers: [.chrome], includeHistory: true))

		let linkCount = try await database.writer.read { db in try Link.fetchCount(db) }
		XCTAssertEqual(linkCount, 0)

		try await database.writer.write { db in
			try DeletedURL.deleteOne(db, key: "https://deleted.example")
			try Link(
				originalUrl: "https://deleted.example",
				normalizedUrl: "https://deleted.example",
				title: "Manual",
				manuallyAdded: true
			).insert(db)
		}

		let manualCount = try await database.writer.read { db in try Link.fetchCount(db) }
		XCTAssertEqual(manualCount, 1)
	}

	func testBrowserSourceDeletionRemovesOrphanImportedLinksOnFutureSync() async throws {
		let fixture = try BrowserFixture()
		try fixture.writeHistory(urls: [
			(id: 1, url: "https://keep.example", title: "Keep"),
			(id: 2, url: "https://remove.example", title: "Remove")
		])

		let database = try FractalLensDatabase(inMemory: true)
		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot])
		)
		_ = try await service.sync(BrowserSyncRequest(browsers: [.chrome], includeHistory: true))

		try fixture.writeHistory(urls: [
			(id: 1, url: "https://keep.example", title: "Keep")
		])
		_ = try await service.sync(BrowserSyncRequest(browsers: [.chrome], includeHistory: true))

		let links = try await database.writer.read { db in
			try Link.order(Column("normalizedUrl")).fetchAll(db)
		}
		XCTAssertEqual(links.map(\.normalizedUrl), ["https://keep.example"])
	}

	func testImportsIndividualChromiumVisitsForTimeViewBackedHistory() async throws {
		let fixture = try BrowserFixture()
		try fixture.writeHistory(urls: [
			(id: 1, url: "https://repeat.example", title: "Older Title")
		], visits: [
			(id: 100, urlID: 1, daysAfterUnixEpoch: 1),
			(id: 101, urlID: 1, daysAfterUnixEpoch: 400)
		])

		let database = try FractalLensDatabase(inMemory: true)
		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot])
		)
		_ = try await service.sync(BrowserSyncRequest(browsers: [.chrome], includeHistory: true))

		let snapshot = try await database.writer.read { db in
			(
				try Link.fetchOne(db)!,
				try LinkVisit.order(Column("visitedAt")).fetchAll(db)
			)
		}

		XCTAssertEqual(snapshot.0.visitCount, 2)
		XCTAssertEqual(snapshot.1.count, 2)
		XCTAssertLessThan(snapshot.1[0].visitedAt, snapshot.1[1].visitedAt)
	}

	func testImportFetchesMetadataAndClassifiesImportedLinks() async throws {
		let fixture = try BrowserFixture()
		try fixture.writeHistory(urls: [
			(id: 1, url: "https://github.com/fractal/lens", title: "Imported title")
		])

		let database = try FractalLensDatabase(inMemory: true)
		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot]),
			metadataFetcher: StaticImportMetadataFetcher(
				metadata: PageMetadata(title: "Fetched title", description: "Fetched description", thumbnail: "thumb")
			),
			classifier: GroupClassifier(database: database)
		)

		_ = try await service.sync(BrowserSyncRequest(browsers: [.chrome], includeHistory: true))

		let snapshot = try await database.writer.read { db in
			(
				try Link.fetchOne(db)!,
				try LinkGroup
					.filter(Column("groupId") == "group-github")
					.fetchOne(db)
			)
		}

		XCTAssertEqual(snapshot.0.title, "Fetched title")
		XCTAssertEqual(snapshot.0.description, "Fetched description")
		XCTAssertEqual(snapshot.0.thumbnail, "thumb")
		XCTAssertEqual(snapshot.1?.assignmentType, AssignmentType.rule.rawValue)
	}

	func testImportPublishesProgressBeforeMetadataFetchCompletes() async throws {
		let fixture = try BrowserFixture()
		try fixture.writeHistory(urls: [
			(id: 1, url: "https://github.com/fractal/lens", title: "Imported title")
		])
		let database = try FractalLensDatabase(inMemory: true)
		let fetcher = BlockingImportMetadataFetcher()
		let progress = ProgressRecorder()
		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot]),
			metadataFetcher: fetcher,
			progress: { event in
				Task { await progress.record(event) }
			}
		)

		let syncTask = Task {
			try await service.sync(BrowserSyncRequest(browsers: [.chrome], includeHistory: true))
		}

		await fetcher.waitUntilStarted()
		try await Task.sleep(nanoseconds: 50_000_000)
		let eventsBeforeMetadataCompleted = await progress.events
		await fetcher.release()
		_ = try await syncTask.value

		XCTAssertTrue(
			eventsBeforeMetadataCompleted.contains { $0.importedCount == 1 },
			"Import count should be visible before slow metadata enrichment completes."
		)
	}

	func testBackgroundMetadataEnrichmentDoesNotBlockSyncCompletion() async throws {
		let fixture = try BrowserFixture()
		try fixture.writeHistory(urls: [
			(id: 1, url: "https://github.com/fractal/lens", title: "Imported title")
		])
		let database = try FractalLensDatabase(inMemory: true)
		let fetcher = BlockingImportMetadataFetcher()
		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot]),
			metadataFetcher: fetcher,
			metadataEnrichmentMode: .background
		)

		let syncTask = Task {
			try await service.sync(BrowserSyncRequest(browsers: [.chrome], includeHistory: true))
		}

		await fetcher.waitUntilStarted()
		let result = try await syncTask.value
		let titleBeforeRelease = try await database.writer.read { db in
			try Link.fetchOne(db)!.title
		}

		XCTAssertEqual(result.importedCount, 1)
		XCTAssertEqual(titleBeforeRelease, "Imported title")

		await fetcher.release()

		var updatedTitle = titleBeforeRelease
		for _ in 0..<20 {
			updatedTitle = try await database.writer.read { db in
				try Link.fetchOne(db)!.title
			}
			if updatedTitle == "Fetched" { break }
			try await Task.sleep(nanoseconds: 25_000_000)
		}
		XCTAssertEqual(updatedTitle, "Fetched")
	}

	func testSyncHonorsExplicitMaxRecordLimitAcrossProfiles() async throws {
		let fixture = try BrowserFixture()
		let records = (1...1200).map { index in
			(id: Int64(index), url: "https://example.com/\(index)", title: "Page \(index)")
		}
		try fixture.writeHistory(urls: records)

		let database = try FractalLensDatabase(inMemory: true)
		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot])
		)

		let result = try await service.sync(
			BrowserSyncRequest(browsers: [.chrome], includeHistory: true, maxRecords: 1000)
		)

		let linkCount = try await database.writer.read { db in
			try Link.fetchCount(db)
		}
		XCTAssertEqual(result.importedCount, 1000)
		XCTAssertEqual(linkCount, 1000)
	}

	func testLast90DaysFiltersHistoryAndBookmarksByTimestamp() async throws {
		let fixture = try BrowserFixture()
		let now = Date()
		let recentDay = chromiumFixtureDay(for: now.addingTimeInterval(-10 * 24 * 60 * 60))
		let oldDay = chromiumFixtureDay(for: now.addingTimeInterval(-120 * 24 * 60 * 60))
		try fixture.writeHistory(urls: [
			(id: Int64(recentDay), url: "https://recent-history.example", title: "Recent History"),
			(id: Int64(oldDay), url: "https://old-history.example", title: "Old History")
		])
		try fixture.writeBookmarks(urls: [
			(id: "\(recentDay + 1)", url: "https://recent-bookmark.example", title: "Recent Bookmark"),
			(id: "\(oldDay + 1)", url: "https://old-bookmark.example", title: "Old Bookmark")
		])

		let database = try FractalLensDatabase(inMemory: true)
		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot])
		)

		let result = try await service.sync(
			BrowserSyncRequest(browsers: [.chrome], includeHistory: true, timeRange: .last90Days)
		)
		let links = try await database.writer.read { db in
			try Link.order(Column("normalizedUrl")).fetchAll(db)
		}

		XCTAssertEqual(result.importedCount, 2)
		XCTAssertEqual(links.map(\.normalizedUrl), [
			"https://recent-bookmark.example",
			"https://recent-history.example"
		])
	}

	func testTotalTimeRangeImportsAllRecords() async throws {
		let fixture = try BrowserFixture()
		let now = Date()
		let recentDay = chromiumFixtureDay(for: now.addingTimeInterval(-10 * 24 * 60 * 60))
		let oldDay = chromiumFixtureDay(for: now.addingTimeInterval(-120 * 24 * 60 * 60))
		try fixture.writeHistory(urls: [
			(id: Int64(recentDay), url: "https://recent.example", title: "Recent"),
			(id: Int64(oldDay), url: "https://old.example", title: "Old")
		])

		let database = try FractalLensDatabase(inMemory: true)
		let service = BrowserImportService(
			database: database,
			locator: BrowserDataLocator(browserRoots: [.chrome: fixture.browserRoot])
		)

		let result = try await service.sync(
			BrowserSyncRequest(browsers: [.chrome], includeHistory: true, timeRange: .total)
		)

		XCTAssertEqual(result.importedCount, 2)
	}

	func testFixedTimeRangesEndAtCurrentDate() {
		let calendar = Calendar(identifier: .gregorian)
		let now = calendar.date(from: DateComponents(year: 2026, month: 6, day: 2, hour: 12))!
		let before2026 = calendar.date(from: DateComponents(year: 2025, month: 12, day: 31))!
		let jan2026 = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!
		let afterNow = calendar.date(from: DateComponents(year: 2026, month: 6, day: 3))!
		let jan2025 = calendar.date(from: DateComponents(year: 2025, month: 1, day: 1))!

		XCTAssertFalse(BrowserSyncTimeRange.year2026.contains(before2026, now: now, calendar: calendar))
		XCTAssertTrue(BrowserSyncTimeRange.year2026.contains(jan2026, now: now, calendar: calendar))
		XCTAssertFalse(BrowserSyncTimeRange.year2026.contains(afterNow, now: now, calendar: calendar))
		XCTAssertTrue(BrowserSyncTimeRange.from2025.contains(jan2025, now: now, calendar: calendar))
		XCTAssertTrue(BrowserSyncTimeRange.from2025.contains(jan2026, now: now, calendar: calendar))
		XCTAssertFalse(BrowserSyncTimeRange.from2025.contains(afterNow, now: now, calendar: calendar))
	}
}

private struct StaticImportMetadataFetcher: MetadataFetching {
	var metadata: PageMetadata

	func fetchMetadata(for url: URL) async throws -> PageMetadata {
		metadata
	}
}

private actor ProgressRecorder {
	private var recordedEvents: [BrowserSyncProgress] = []

	var events: [BrowserSyncProgress] {
		recordedEvents
	}

	func record(_ event: BrowserSyncProgress) {
		recordedEvents.append(event)
	}
}

private actor BlockingImportMetadataFetcher: MetadataFetching {
	private var startedContinuation: CheckedContinuation<Void, Never>?
	private var releaseContinuation: CheckedContinuation<Void, Never>?
	private var started = false
	private var released = false

	func fetchMetadata(for url: URL) async throws -> PageMetadata {
		markStarted()
		await waitForRelease()
		return PageMetadata(title: "Fetched")
	}

	func waitUntilStarted() async {
		if started { return }
		await withCheckedContinuation { continuation in
			startedContinuation = continuation
		}
	}

	func release() {
		released = true
		releaseContinuation?.resume()
		releaseContinuation = nil
	}

	private func markStarted() {
		started = true
		startedContinuation?.resume()
		startedContinuation = nil
	}

	private func waitForRelease() async {
		if released { return }
		await withCheckedContinuation { continuation in
			releaseContinuation = continuation
		}
	}
}

private final class BrowserFixture {
	let root: URL
	let browserRoot: URL
	let defaultProfile: URL

	init() throws {
		root = FileManager.default.temporaryDirectory
			.appendingPathComponent("FractalLensBrowserFixture-\(UUID().uuidString)", isDirectory: true)
		browserRoot = root.appendingPathComponent("Chrome", isDirectory: true)
		defaultProfile = browserRoot.appendingPathComponent("Default", isDirectory: true)
		try FileManager.default.createDirectory(at: defaultProfile, withIntermediateDirectories: true)
	}

	deinit {
		try? FileManager.default.removeItem(at: root)
	}

	func writeHistory(
		urls: [(id: Int64, url: String, title: String)],
		visits: [(id: Int64, urlID: Int64, daysAfterUnixEpoch: Int)]? = nil,
		profile: URL? = nil
	) throws {
		let profile = profile ?? defaultProfile
		let history = profile.appendingPathComponent("History")
		try? FileManager.default.removeItem(at: history)
		let queue = try DatabaseQueue(path: history.path)
		try queue.write { db in
			try db.create(table: "urls") { table in
				table.column("id", .integer).primaryKey()
				table.column("url", .text).notNull()
				table.column("title", .text).notNull()
				table.column("last_visit_time", .integer).notNull()
				table.column("visit_count", .integer).notNull()
			}
			if let visits {
				try db.create(table: "visits") { table in
					table.column("id", .integer).primaryKey()
					table.column("url", .integer).notNull()
					table.column("visit_time", .integer).notNull()
				}
				for visit in visits {
					try db.execute(
						sql: "INSERT INTO visits (id, url, visit_time) VALUES (?, ?, ?)",
						arguments: [visit.id, visit.urlID, chromiumFixtureTimestamp(daysAfterUnixEpoch: visit.daysAfterUnixEpoch)]
					)
				}
			}
			for item in urls {
				try db.execute(
					sql: "INSERT INTO urls (id, url, title, last_visit_time, visit_count) VALUES (?, ?, ?, ?, ?)",
					arguments: [item.id, item.url, item.title, chromiumFixtureTimestamp(daysAfterUnixEpoch: Int(item.id)), 1]
				)
			}
		}
	}

	func writeBookmarks(urls: [(id: String, url: String, title: String)]) throws {
		let children = urls.map { item in
			"""
			{"id":"\(item.id)","name":"\(item.title)","type":"url","url":"\(item.url)","date_added":"\(chromiumFixtureTimestamp(daysAfterUnixEpoch: Int(item.id) ?? 1))"}
			"""
		}
		let json = """
		{
		  "roots": {
		    "bookmark_bar": {
		      "children": [\(children.joined(separator: ","))],
		      "name": "Bookmarks Bar",
		      "type": "folder"
		    },
		    "other": {"children": [], "name": "Other Bookmarks", "type": "folder"},
		    "synced": {"children": [], "name": "Mobile Bookmarks", "type": "folder"}
		  }
		}
		"""
		try Data(json.utf8).write(to: defaultProfile.appendingPathComponent("Bookmarks"))
	}

	func createProfile(named name: String) throws -> URL {
		let profile = browserRoot.appendingPathComponent(name, isDirectory: true)
		try FileManager.default.createDirectory(at: profile, withIntermediateDirectories: true)
		return profile
	}

	func writeFakeApplication(named name: String, bundleIdentifier: String) throws -> URL {
		let app = root.appendingPathComponent(name, isDirectory: true)
		let contents = app.appendingPathComponent("Contents", isDirectory: true)
		try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
		let plist = """
		<?xml version="1.0" encoding="UTF-8"?>
		<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
		<plist version="1.0">
		<dict>
			<key>CFBundleIdentifier</key>
			<string>\(bundleIdentifier)</string>
		</dict>
		</plist>
		"""
		try Data(plist.utf8).write(to: contents.appendingPathComponent("Info.plist"))
		return app
	}
}

private func chromiumFixtureTimestamp(daysAfterUnixEpoch: Int) -> Int64 {
	let seconds = 11_644_473_600 + (daysAfterUnixEpoch * 86_400)
	return Int64(seconds) * 1_000_000
}

private func chromiumFixtureDay(for date: Date) -> Int {
	Int(date.timeIntervalSince1970 / 86_400)
}
