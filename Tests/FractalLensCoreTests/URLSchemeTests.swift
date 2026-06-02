import FractalLensCore
import GRDB
import XCTest

final class URLSchemeTests: XCTestCase {
	func testNormalAddURLReturnsPrefilledRequestWithoutWritingLink() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		let handler = URLSchemeHandler(database: database, metadataFetcher: nil)

		let result = try await handler.handle(URL(string: "fractallens://add?url=https%3A%2F%2Fexample.com%2Fone&title=Example&description=From%20extension&thumbnail=https%3A%2F%2Fexample.com%2Fthumb.png&group=AI%20Chat")!)

		guard case .presentAddLink(let request) = result else {
			return XCTFail("Expected presentAddLink, got \(result)")
		}
		XCTAssertEqual(request.url, "https://example.com/one")
		XCTAssertEqual(request.title, "Example")
		XCTAssertEqual(request.description, "From extension")
		XCTAssertEqual(request.thumbnail, "https://example.com/thumb.png")
		XCTAssertEqual(request.groupName, "AI Chat")
		let count = try await database.writer.read { db in try Link.fetchCount(db) }
		XCTAssertEqual(count, 0)
	}

	func testQuickAddWritesExtensionLinkToMatchingGroupAndStoresLastGroup() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		let settingsStore = AppSettingsStore(userDefaults: UserDefaults(suiteName: "URLSchemeTests-\(UUID().uuidString)")!)
		let handler = URLSchemeHandler(database: database, metadataFetcher: nil, appSettingsStore: settingsStore)

		let result = try await handler.handle(URL(string: "fractallens://add?url=https%3A%2F%2Fchatgpt.com%2Fc%2Fabc&title=ChatGPT&group=AI%20Chat&quick=true")!)

		guard case .quickAdded(let linkID) = result else {
			return XCTFail("Expected quickAdded, got \(result)")
		}
		let snapshot = try await database.writer.read { db -> (Link, [String]) in
			let link = try Link.fetchOne(db, key: linkID)!
			let groups = try String.fetchAll(
				db,
				sql: """
				SELECT groups.name
				FROM groups
				JOIN link_groups ON link_groups.groupId = groups.id
				WHERE link_groups.linkId = ? AND link_groups.assignmentType IN ('rule', 'manualInclude')
				ORDER BY groups.sortOrder
				""",
				arguments: [linkID]
			)
			return (link, groups)
		}

		XCTAssertEqual(snapshot.0.title, "ChatGPT")
		XCTAssertTrue(snapshot.0.manuallyAdded)
		XCTAssertTrue(snapshot.1.contains("AI Chat"))
		XCTAssertEqual(settingsStore.load().lastExtensionGroupName, "AI Chat")
	}

	func testQuickAddFallsBackToOtherAndCanTargetStarred() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		let handler = URLSchemeHandler(database: database, metadataFetcher: nil)

		let result = try await handler.handle(URL(string: "fractallens://add?url=https%3A%2F%2Fexample.com%2Fstarred&title=Saved&group=Missing&quick=true&starred=true")!)

		guard case .quickAdded(let linkID) = result else {
			return XCTFail("Expected quickAdded, got \(result)")
		}
		let groupNames = try await database.writer.read { db in
			try String.fetchAll(
				db,
				sql: """
				SELECT groups.name
				FROM groups
				JOIN link_groups ON link_groups.groupId = groups.id
				WHERE link_groups.linkId = ? AND link_groups.assignmentType IN ('rule', 'manualInclude')
				ORDER BY groups.sortOrder
				""",
				arguments: [linkID]
			)
		}

		XCTAssertTrue(groupNames.contains("Starred"))
		XCTAssertTrue(groupNames.contains("Other"))
	}

	func testQuickAddCanTargetStarredByGroupName() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		let handler = URLSchemeHandler(database: database, metadataFetcher: nil)

		let result = try await handler.handle(URL(string: "fractallens://add?url=https%3A%2F%2Fexample.com%2Fnamed-star&title=Saved&group=Starred&quick=true")!)

		guard case .quickAdded(let linkID) = result else {
			return XCTFail("Expected quickAdded, got \(result)")
		}
		let groupNames = try await database.writer.read { db in
			try String.fetchAll(
				db,
				sql: """
				SELECT groups.name
				FROM groups
				JOIN link_groups ON link_groups.groupId = groups.id
				WHERE link_groups.linkId = ? AND link_groups.assignmentType IN ('rule', 'manualInclude')
				ORDER BY groups.sortOrder
				""",
				arguments: [linkID]
			)
		}

		XCTAssertTrue(groupNames.contains("Starred"))
		XCTAssertTrue(groupNames.contains("Other"))
	}
}
