import FractalLensCore
import GRDB
import XCTest

final class PersistenceTests: XCTestCase {
	func testMigratesRequiredMilestoneOneTables() throws {
		let database = try FractalLensDatabase(inMemory: true)
		let tables = try database.writer.read { db in
			try String.fetchAll(
				db,
				sql: """
				SELECT name FROM sqlite_master
				WHERE type = 'table'
				ORDER BY name
				"""
			)
		}

		for table in [
			"browser_sources",
			"deleted_urls",
			"groups",
			"link_groups",
			"link_visits",
			"links",
			"sync_runs",
			"themes"
		] {
			XCTAssertTrue(tables.contains(table), "Missing table \(table)")
		}
	}

	func testSeedsDefaultGroupsAndSpecialGroups() throws {
		let database = try FractalLensDatabase(inMemory: true)
		let groups = try database.writer.read { db in
			try FractalGroup
				.order(Column("sortOrder"))
				.fetchAll(db)
		}

		XCTAssertEqual(groups.map(\.name), [
			"AI",
			"Design & Webdev",
			"Svelte",
			"YouTube",
			"GitHub",
			"Google",
			"Civitai",
			"AI Chat",
			"Twitter",
			"Social",
			"Starred",
			"Other"
		])
		XCTAssertEqual(groups.first { $0.name == "AI" }?.color, "#7048e8")
		XCTAssertEqual(groups.first { $0.name == "AI Chat" }?.color, "#f06595")
		XCTAssertEqual(groups.first { $0.name == "Twitter" }?.color, "#74c0fc")
		XCTAssertEqual(groups.first { $0.name == "Social" }?.color, "#74c0fc")
		XCTAssertEqual(groups.first { $0.name == "Starred" }?.isSpecial, true)
		XCTAssertEqual(groups.first { $0.name == "Other" }?.isSpecial, true)
	}

	func testScopedDefaultGroupRefreshUpdatesAIRules() throws {
		let database = try FractalLensDatabase(inMemory: true)
		try database.writer.write { db in
			try db.execute(sql: "UPDATE groups SET blacklist = '[]' WHERE id = 'group-ai'")
			try DefaultGroupSeeder().seed(in: db, ids: ["group-ai"], updateExisting: true)
		}

		let blacklist = try database.writer.read { db -> [GroupRule] in
			let group = try XCTUnwrap(FractalGroup.fetchOne(db, key: "group-ai"))
			return try JSONDecoder().decode([GroupRule].self, from: Data(group.blacklist.utf8))
		}
		let blacklistDomains = Set(blacklist.map(\.value))

		XCTAssertTrue(blacklistDomains.contains("chatgpt.com"))
		XCTAssertTrue(blacklistDomains.contains("chat.openai.com"))
		XCTAssertTrue(blacklistDomains.contains("gemini.google.com"))
		XCTAssertTrue(blacklistDomains.contains("claude.ai"))
	}

	func testLinkSchemaSupportsFieldEditLocksAndUniqueNormalizedURL() throws {
		let database = try FractalLensDatabase(inMemory: true)
		let now = Date()
		let link = Link(
			id: "link-1",
			originalUrl: "https://example.com/?utm_source=test",
			normalizedUrl: "https://example.com/",
			title: "Example",
			titleUserEdited: true,
			descriptionUserEdited: true,
			thumbnailUserEdited: true,
			groupAssignmentUserEdited: true,
			createdAt: now,
			updatedAt: now
		)

		try database.writer.write { db in
			try link.insert(db)
		}

		let fetched = try database.writer.read { db in
			try Link.fetchOne(db, key: "link-1")
		}

		XCTAssertEqual(fetched?.normalizedUrl, "https://example.com/")
		XCTAssertEqual(fetched?.titleUserEdited, true)
		XCTAssertEqual(fetched?.descriptionUserEdited, true)
		XCTAssertEqual(fetched?.thumbnailUserEdited, true)
		XCTAssertEqual(fetched?.groupAssignmentUserEdited, true)

		let duplicate = Link(
			id: "link-2",
			originalUrl: "https://example.com/#fragment",
			normalizedUrl: "https://example.com/",
			createdAt: now,
			updatedAt: now
		)

		XCTAssertThrowsError(try database.writer.write { db in
			try duplicate.insert(db)
		})
	}

	func testManualGroupAssignmentTypesAreEnforced() throws {
		let database = try FractalLensDatabase(inMemory: true)
		let now = Date()
		try database.writer.write { db in
			try Link(
				id: "link-1",
				originalUrl: "https://github.com/example/repo",
				normalizedUrl: "https://github.com/example/repo",
				createdAt: now,
				updatedAt: now
			).insert(db)

			try LinkGroup(
				linkId: "link-1",
				groupId: "group-github",
				assignmentType: AssignmentType.manualInclude.rawValue,
				createdAt: now,
				updatedAt: now
			).insert(db)
		}

		let assignment = try database.writer.read { db in
			try LinkGroup
				.filter(Column("linkId") == "link-1" && Column("groupId") == "group-github")
				.fetchOne(db)
		}
		XCTAssertEqual(assignment?.assignmentType, AssignmentType.manualInclude.rawValue)

		XCTAssertThrowsError(try database.writer.write { db in
			try db.execute(
				sql: """
				INSERT INTO link_groups (linkId, groupId, assignmentType, createdAt, updatedAt)
				VALUES (?, ?, ?, ?, ?)
				""",
				arguments: ["link-1", "group-github", "invalid", now, now]
			)
		})
	}

	func testSettingsStoreRoundTripsCodableSettingsForBackup() throws {
		let suiteName = "FractalLensCoreTests-\(UUID().uuidString)"
		let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
		defer { defaults.removePersistentDomain(forName: suiteName) }

		let store = AppSettingsStore(userDefaults: defaults)
		let settings = FractalLensAppSettings(
			selectedThemeID: "theme-1",
			selectedThemeMode: .light,
			defaultMarkdownExportDirectory: "/tmp/fractal",
			globalViewMode: .grid,
			lastSelectedTabID: "history"
		)

		try store.save(settings)
		XCTAssertEqual(store.load(), settings)
		XCTAssertFalse(try store.exportData().isEmpty)
	}

	func testSeedsDefaultThemeTokens() throws {
		let database = try FractalLensDatabase(inMemory: true)
		let store = ThemeTokenStore()
		let themes = try database.writer.read { db in
			try FractalTheme.order(Column("id")).fetchAll(db)
		}
		let dark = try XCTUnwrap(themes.first { $0.id == DefaultThemes.darkID })
		let light = try XCTUnwrap(themes.first { $0.id == DefaultThemes.lightID })
		let darkTokens = try store.decode(dark.tokens)
		let lightTokens = try store.decode(light.tokens)

		XCTAssertEqual(dark.type, ThemeMode.dark.rawValue)
		XCTAssertEqual(light.type, ThemeMode.light.rawValue)
		XCTAssertEqual(darkTokens.browserSyncPanelBackground, "#0E0E0E")
		XCTAssertEqual(darkTokens.consolePanelBackground, "#0E0E0E")
		XCTAssertEqual(darkTokens.primaryButtonHoverBackground, "#2AA00D")
		XCTAssertEqual(darkTokens.colorPanel, "#0E0E0E")
		XCTAssertEqual(darkTokens.colorPanel2, "#121212")
		XCTAssertEqual(darkTokens.colorMainSurface, "#080808")
		XCTAssertEqual(darkTokens.colorBorder, "#1B1B1B")
		XCTAssertEqual(darkTokens.colorBorderCard, "#313131")
		XCTAssertEqual(darkTokens.colorTheme, "#338917")
		XCTAssertEqual(darkTokens.colorCardFill, "#BABABA")
		XCTAssertEqual(darkTokens.fontSizeSetting, .default)
		XCTAssertEqual(darkTokens.smallBodySize, 14)
		XCTAssertEqual(darkTokens.bigHeaderSize, 24)
		XCTAssertEqual(lightTokens.browserSyncPanelBackground, "#FAFAFA")
		XCTAssertEqual(lightTokens.consolePanelBackground, "#FAFAFA")
		XCTAssertEqual(lightTokens.primaryBorder, "#EAEAEA")
		XCTAssertEqual(lightTokens.primaryButtonText, "#171616")
		XCTAssertEqual(lightTokens.colorPanel, "#F4F3EE")
		XCTAssertEqual(lightTokens.colorMainSurface, "#FDFDFC")
		XCTAssertEqual(lightTokens.colorTheme, "#338917")
	}

	func testThemeTokensDecodeOldSavedThemePayloadsWithDefaults() throws {
		let legacyJSON = """
		{
		  "primaryBackground" : "#121212",
		  "alternateSurface" : "#151515",
		  "primaryButtonBackground" : "#1E7509",
		  "primaryButtonText" : "#FFFFFF"
		}
		"""

		let tokens = try ThemeTokenStore().decode(legacyJSON)

		XCTAssertEqual(tokens.primaryBackground, "#121212")
		XCTAssertEqual(tokens.primaryButtonBorder, "#1E7509")
		XCTAssertEqual(tokens.primaryButtonHoverBackground, "#2AA00D")
		XCTAssertEqual(tokens.fontSizeSetting, .default)
		XCTAssertEqual(tokens.bodySize, 16)
		XCTAssertEqual(tokens.colorPanel, "#0E0E0E")
		XCTAssertEqual(tokens.colorBorderCard, "#313131")
		XCTAssertEqual(tokens.colorTheme, "#338917")
	}

	func testThemeTokensPersistExpandedDesignTokenPayloads() throws {
		let database = try FractalLensDatabase(inMemory: true)
		let store = ThemeTokenStore()
		var tokens = DefaultThemes.dark
		tokens.colorTheme = "#44AA22"
		tokens.colorCardFill = "#CCCCCC"

		let theme = FractalTheme(
			id: "custom-theme",
			name: "Custom Theme",
			type: ThemeMode.dark.rawValue,
			tokens: try store.encode(tokens)
		)

		try database.writer.write { db in
			try theme.save(db)
		}

		let fetched = try database.writer.read { db in
			try FractalTheme.fetchOne(db, key: "custom-theme")
		}
		let decoded = try store.decode(try XCTUnwrap(fetched?.tokens))

		XCTAssertEqual(decoded.colorTheme, "#44AA22")
		XCTAssertEqual(decoded.colorCardFill, "#CCCCCC")
	}

	func testRemainingMilestoneOneTableRecordsPersist() throws {
		let database = try FractalLensDatabase(inMemory: true)
		let now = Date()

		try database.writer.write { db in
			try Link(
				id: "link-1",
				originalUrl: "https://example.com",
				normalizedUrl: "https://example.com",
				createdAt: now,
				updatedAt: now
			).insert(db)

			try DeletedURL(normalizedUrl: "https://deleted.example", originalUrl: "https://deleted.example").insert(db)
			try BrowserSource(
				linkId: "link-1",
				browser: SourceBrowser.chrome.rawValue,
				sourceKind: SourceKind.history.rawValue,
				firstSeenAt: now,
				lastSeenAt: now
			).insert(db)
			try FractalTheme(name: "Default Dark", type: ThemeMode.dark.rawValue, tokens: "{}", createdAt: now, updatedAt: now).insert(db)
			try SyncRun(status: SyncRunStatus.running.rawValue, browser: SourceBrowser.chrome.rawValue).insert(db)
		}

		let counts = try database.writer.read { db in
			try [
				DeletedURL.fetchCount(db),
				BrowserSource.fetchCount(db),
				FractalTheme.fetchCount(db),
				SyncRun.fetchCount(db)
			]
		}

		XCTAssertEqual(counts, [1, 1, 3, 1])
	}

	func testMaintenanceMergesExistingGoogleDriveDuplicatesByCurrentCanonicalURL() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		let now = Date()
		let old = now.addingTimeInterval(-100)
		let fileID = "1A2B3C4D5E6F7G8H9I"
		let directURL = "https://drive.google.com/file/d/\(fileID)/view?usp=sharing"
		let redirectedURL = "https://accounts.google.com/ServiceLogin?continue=https%3A%2F%2Fdrive.google.com%2Ffile%2Fd%2F\(fileID)%2Fview%3Fusp%3Dsharing"

		try await database.writer.write { db in
			try Link(
				id: "direct",
				originalUrl: directURL,
				normalizedUrl: directURL,
				title: "Direct",
				lastVisitedAt: old,
				sourceBrowsers: "[\"Chrome\"]",
				createdAt: old,
				updatedAt: old
			).insert(db)
			try Link(
				id: "redirected",
				originalUrl: redirectedURL,
				normalizedUrl: redirectedURL,
				title: "Redirected",
				isStarred: true,
				lastVisitedAt: now,
				sourceBrowsers: "[\"Brave\"]",
				createdAt: now,
				updatedAt: now
			).insert(db)
			try LinkVisit(linkId: "direct", visitedAt: old, sourceBrowser: "Chrome", sourceKind: "history").insert(db)
			try LinkVisit(linkId: "redirected", visitedAt: now, sourceBrowser: "Brave", sourceKind: "history").insert(db)
			try BrowserSource(linkId: "direct", browser: "Chrome", sourceKind: "history", firstSeenAt: old, lastSeenAt: old).insert(db)
			try BrowserSource(linkId: "redirected", browser: "Brave", sourceKind: "history", firstSeenAt: now, lastSeenAt: now).insert(db)
			try LinkGroup(linkId: "direct", groupId: "group-google", assignmentType: AssignmentType.rule.rawValue).insert(db)
			try LinkGroup(linkId: "redirected", groupId: "group-google", assignmentType: AssignmentType.manualInclude.rawValue, pinnedToTop: true).insert(db)
		}

		let mergedCount = try await LinkMaintenanceService(database: database).mergeDuplicateCanonicalLinks()

		let snapshot = try await database.writer.read { db -> (links: [Link], visits: [LinkVisit], sources: [BrowserSource], groups: [LinkGroup]) in
			(
				try Link.fetchAll(db),
				try LinkVisit.fetchAll(db),
				try BrowserSource.order(Column("browser")).fetchAll(db),
				try LinkGroup.fetchAll(db)
			)
		}

		XCTAssertEqual(mergedCount, 1)
		XCTAssertEqual(snapshot.links.count, 1)
		XCTAssertEqual(snapshot.links[0].normalizedUrl, "https://drive.google.com/file/d/\(fileID)")
		XCTAssertEqual(snapshot.links[0].isStarred, true)
		XCTAssertEqual(snapshot.links[0].visitCount, 2)
		XCTAssertEqual(snapshot.sources.map(\.browser), ["Brave", "Chrome"])
		XCTAssertEqual(Set(snapshot.visits.map(\.linkId)), [snapshot.links[0].id])
		XCTAssertEqual(snapshot.groups.count, 1)
		XCTAssertEqual(snapshot.groups[0].assignmentType, AssignmentType.manualInclude.rawValue)
		XCTAssertEqual(snapshot.groups[0].pinnedToTop, true)
	}
}
