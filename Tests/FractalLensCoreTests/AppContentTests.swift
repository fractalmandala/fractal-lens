import FractalLensCore
import GRDB
import XCTest

final class AppContentTests: XCTestCase {
	func testLoadsHistoryGroupsCountsAndGroupLinks() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		let older = Date(timeIntervalSince1970: 100)
		let newer = Date(timeIntervalSince1970: 200)
		try await database.writer.write { db in
			try Link(
				id: "github-link",
				originalUrl: "https://github.com/fractal/lens",
				normalizedUrl: "https://github.com/fractal/lens",
				title: "GitHub",
				description: "Repo",
				lastVisitedAt: newer,
				visitCount: 3
			).insert(db)
			try Link(
				id: "other-link",
				originalUrl: "https://example.com",
				normalizedUrl: "https://example.com",
				title: "Example",
				lastVisitedAt: older,
				visitCount: 1
			).insert(db)
			try LinkGroup(linkId: "github-link", groupId: "group-github", assignmentType: AssignmentType.rule.rawValue).insert(db)
			try LinkGroup(linkId: "other-link", groupId: "group-other", assignmentType: AssignmentType.rule.rawValue).insert(db)
		}

		let store = AppContentStore(database: database)
		let history = try await store.historyLinks(limit: 1000)
		let historyCount = try await store.historyLinkCount()
		let groups = try await store.sidebarGroups()
		let githubLinks = try await store.links(inGroupID: "group-github", limit: 1000)

		XCTAssertEqual(history.map(\.id), ["github-link", "other-link"])
		XCTAssertEqual(historyCount, 2)
		XCTAssertEqual(history.first?.groupNames, ["GitHub"])
		XCTAssertEqual(history.first?.groupColors, ["#ae3ec9"])
		XCTAssertEqual(groups.first { $0.id == "group-github" }?.linkCount, 1)
		XCTAssertEqual(groups.first { $0.id == "group-other" }?.linkCount, 1)
		XCTAssertEqual(githubLinks.map(\.id), ["github-link"])
	}

	func testSidebarGroupsExposePreferredBrowser() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		try await database.writer.write { db in
			try db.execute(
				sql: "UPDATE groups SET preferredBrowser = ? WHERE id = ?",
				arguments: [SourceBrowser.brave.rawValue, "group-github"]
			)
		}

		let groups = try await AppContentStore(database: database).sidebarGroups()

		XCTAssertEqual(groups.first { $0.id == "group-github" }?.preferredBrowser, SourceBrowser.brave.rawValue)
	}

	func testLoadsTimeSectionsWithOneLinkPerPeriod() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		let calendar = Calendar(identifier: .gregorian)
		let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 2, hour: 12)))
		let yesterday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: 12)))
		let previousYear = try XCTUnwrap(calendar.date(from: DateComponents(year: 2025, month: 5, day: 1, hour: 12)))

		try await database.writer.write { db in
			try Link(
				id: "repeat-link",
				originalUrl: "https://example.com/repeat",
				normalizedUrl: "https://example.com/repeat",
				title: "Repeat",
				lastVisitedAt: now,
				visitCount: 3
			).insert(db)
			try Link(
				id: "old-link",
				originalUrl: "https://example.com/old",
				normalizedUrl: "https://example.com/old",
				title: "Old",
				lastVisitedAt: previousYear,
				visitCount: 1
			).insert(db)
			try LinkVisit(linkId: "repeat-link", visitedAt: yesterday, sourceBrowser: "Chrome", sourceKind: "history").insert(db)
			try LinkVisit(linkId: "repeat-link", visitedAt: now, sourceBrowser: "Chrome", sourceKind: "history").insert(db)
			try LinkVisit(linkId: "old-link", visitedAt: previousYear, sourceBrowser: "Chrome", sourceKind: "history").insert(db)
		}

		let sections = try await AppContentStore(database: database).timeSections(now: now)

		XCTAssertEqual(sections.first { $0.title == "Today's Links" }?.links.map(\.id), ["repeat-link"])
		XCTAssertEqual(sections.first { $0.title == "Yesterday's Links" }?.links.map(\.id), ["repeat-link"])
		XCTAssertEqual(sections.first { $0.title == "Links 2025" }?.links.map(\.id), ["old-link"])
	}

	func testPinnedGroupLinksSortFirstAlphabeticallyBeforeNormalSort() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		let old = Date(timeIntervalSince1970: 100)
		let recent = Date(timeIntervalSince1970: 300)
		try await database.writer.write { db in
			try Link(id: "zulu", originalUrl: "https://example.com/zulu", normalizedUrl: "https://example.com/zulu", title: "Zulu", lastVisitedAt: old).insert(db)
			try Link(id: "alpha", originalUrl: "https://example.com/alpha", normalizedUrl: "https://example.com/alpha", title: "Alpha", lastVisitedAt: old).insert(db)
			try Link(id: "recent", originalUrl: "https://example.com/recent", normalizedUrl: "https://example.com/recent", title: "Recent", lastVisitedAt: recent).insert(db)
			try db.execute(
				sql: """
				INSERT INTO link_groups (linkId, groupId, assignmentType, pinnedToTop, createdAt, updatedAt)
				VALUES
					('zulu', 'group-github', 'manualInclude', 1, ?, ?),
					('alpha', 'group-github', 'manualInclude', 1, ?, ?),
					('recent', 'group-github', 'manualInclude', 0, ?, ?)
				""",
				arguments: [Date(), Date(), Date(), Date(), Date(), Date()]
			)
		}

		let links = try await AppContentStore(database: database).links(inGroupID: "group-github", limit: 1000)

		XCTAssertEqual(links.map(\.id), ["alpha", "zulu", "recent"])
		XCTAssertEqual(links.map(\.isPinnedToTop), [true, true, false])
	}

	func testFuzzySearchFindsCurrentTabLinksByTitleURLAndDescription() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		try await database.writer.write { db in
			try Link(
				id: "github",
				originalUrl: "https://github.com/fractal/lens",
				normalizedUrl: "https://github.com/fractal/lens",
				title: "Repository",
				description: "Code hosting"
			).insert(db)
			try Link(
				id: "design",
				originalUrl: "https://example.com/design",
				normalizedUrl: "https://example.com/design",
				title: "Interface Notes",
				description: "Visual references"
			).insert(db)
			try LinkGroup(linkId: "github", groupId: "group-github", assignmentType: AssignmentType.rule.rawValue).insert(db)
			try LinkGroup(linkId: "design", groupId: "group-design-webdev", assignmentType: AssignmentType.rule.rawValue).insert(db)
		}

		let store = AppContentStore(database: database)
		let urlMatches = try await store.historyLinks(limit: 1000, offset: 0, search: "gthb")
		let descriptionMatches = try await store.links(inGroupID: "group-design-webdev", limit: 1000, offset: 0, search: "vsref")

		XCTAssertEqual(urlMatches.map(\.id), ["github"])
		XCTAssertEqual(descriptionMatches.map(\.id), ["design"])
	}

	func testGlobalSearchGroupsHistoryAndDuplicateGroupMemberships() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		try await database.writer.write { db in
			try Link(
				id: "shared",
				originalUrl: "https://github.com/fractal/lens",
				normalizedUrl: "https://github.com/fractal/lens",
				title: "Fractal Lens",
				description: "Repository"
			).insert(db)
			try LinkGroup(linkId: "shared", groupId: "group-github", assignmentType: AssignmentType.rule.rawValue).insert(db)
			try LinkGroup(linkId: "shared", groupId: "group-ai", assignmentType: AssignmentType.manualInclude.rawValue).insert(db)
		}

		let sections = try await AppContentStore(database: database).globalSearch(query: "frctl")

		XCTAssertEqual(sections.map(\.title), ["History", "AI", "GitHub"])
		XCTAssertEqual(sections.flatMap { $0.links.map(\.id) }, ["shared", "shared", "shared"])
	}
}
