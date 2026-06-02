import FractalLensCore
import GRDB
import XCTest

final class ClassificationTests: XCTestCase {
	func testMatcherSupportsDomainSubstringKeywordTargetsAndCaseSensitivity() throws {
		let matcher = GroupRuleMatcher()
		let link = Link(
			originalUrl: "https://mail.google.com/inbox?query=AI",
			normalizedUrl: "https://mail.google.com/inbox",
			title: "AI Research",
			description: "component library notes"
		)

		XCTAssertTrue(matcher.matches(.domain("google.com"), link: link))
		XCTAssertTrue(matcher.matches(.substring("Research", target: .title), link: link))
		XCTAssertTrue(matcher.matches(.keyword("AI", target: .title), link: link))
		XCTAssertTrue(matcher.matches(.keyword("component library", target: .description), link: link))
		XCTAssertFalse(matcher.matches(.keyword("ai", target: .url), link: link), "ai must not match mail")
		XCTAssertFalse(matcher.matches(.substring("research", target: .title), link: link), "matching is case-sensitive")
	}

	func testClassifierAppliesBlacklistManualOverridesOtherAndSkipsStarred() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		try await database.writer.write { db in
			try Link(
				id: "github-link",
				originalUrl: "https://github.com/fractal/lens",
				normalizedUrl: "https://github.com/fractal/lens",
				title: "GitHub repo"
			).insert(db)
			try Link(
				id: "excluded-link",
				originalUrl: "https://github.com/fractal/private",
				normalizedUrl: "https://github.com/fractal/private",
				title: "GitHub private"
			).insert(db)
			try Link(
				id: "manual-link",
				originalUrl: "https://example.com/manual",
				normalizedUrl: "https://example.com/manual",
				title: "Manual"
			).insert(db)
			try Link(
				id: "other-link",
				originalUrl: "https://unknown.example",
				normalizedUrl: "https://unknown.example",
				title: "Unknown"
			).insert(db)

			try db.execute(
				sql: "UPDATE groups SET blacklist = ? WHERE id = ?",
				arguments: [rulesJSON([.substring("private", target: .url)]), "group-github"]
			)
			try LinkGroup(
				linkId: "excluded-link",
				groupId: "group-github",
				assignmentType: AssignmentType.manualExclude.rawValue
			).insert(db)
			try LinkGroup(
				linkId: "manual-link",
				groupId: "group-ai",
				assignmentType: AssignmentType.manualInclude.rawValue
			).insert(db)
			try LinkGroup(
				linkId: "github-link",
				groupId: "group-starred",
				assignmentType: AssignmentType.manualInclude.rawValue
			).insert(db)
		}

		try await GroupClassifier(database: database).reclassify(ReclassificationRequest())

		let assignments = try await database.writer.read { db in
			try LinkGroup
				.order(Column("linkId"), Column("groupId"))
				.fetchAll(db)
		}
		let keys = Set(assignments.map { "\($0.linkId):\($0.groupId):\($0.assignmentType)" })

		XCTAssertTrue(keys.contains("github-link:group-github:rule"))
		XCTAssertTrue(keys.contains("github-link:group-starred:manualInclude"))
		XCTAssertTrue(keys.contains("excluded-link:group-github:manualExclude"))
		XCTAssertFalse(keys.contains("excluded-link:group-github:rule"))
		XCTAssertTrue(keys.contains("manual-link:group-ai:manualInclude"))
		XCTAssertTrue(keys.contains("other-link:group-other:rule"))
		XCTAssertFalse(keys.contains("github-link:group-other:rule"))
		XCTAssertFalse(assignments.contains { $0.groupId == "group-starred" && $0.assignmentType == AssignmentType.rule.rawValue })
	}

	func testDefaultClassifierSeparatesAIChatFromAIAndClassifiesSocialDomains() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		try await database.writer.write { db in
			try Link(
				id: "chatgpt-link",
				originalUrl: "https://chatgpt.com/c/abc",
				normalizedUrl: "https://chatgpt.com/c/abc",
				title: "ChatGPT conversation about Svelte design"
			).insert(db)
			try Link(
				id: "claude-design-link",
				originalUrl: "https://claude.ai/design/project",
				normalizedUrl: "https://claude.ai/design/project",
				title: "Claude design"
			).insert(db)
			try Link(
				id: "twitter-link",
				originalUrl: "https://x.com/fractalmandala/status/123",
				normalizedUrl: "https://x.com/fractalmandala/status/123",
				title: "X post about AI systems"
			).insert(db)
			try Link(
				id: "chatgpt-redirect-link",
				originalUrl: "https://auth.openai.com/api/accounts/authorize?redirect_uri=https%3A%2F%2Fchatgpt.com%2Fapi%2Fauth%2Fcallback%2Fopenai",
				normalizedUrl: "https://auth.openai.com/api/accounts/authorize",
				title: "Sign in - Google Accounts"
			).insert(db)
			try Link(
				id: "chatgpt-title-link",
				originalUrl: "https://accounts.google.com/o/oauth2/v2/auth?redirect_uri=https%3A%2F%2Fauth.openai.com%2Fapi%2Faccounts%2Fcallback%2Fgoogle",
				normalizedUrl: "https://accounts.google.com/o/oauth2/v2/auth",
				title: "ChatGPT"
			).insert(db)
			try Link(
				id: "linkedin-link",
				originalUrl: "https://www.linkedin.com/in/example",
				normalizedUrl: "https://www.linkedin.com/in/example",
				title: "LinkedIn profile"
			).insert(db)
			try Link(
				id: "instagram-link",
				originalUrl: "https://help.instagram.com/article",
				normalizedUrl: "https://help.instagram.com/article",
				title: "Instagram help"
			).insert(db)
			try Link(
				id: "facebook-link",
				originalUrl: "https://m.facebook.com/story.php?id=1",
				normalizedUrl: "https://m.facebook.com/story.php?id=1",
				title: "Facebook story"
			).insert(db)
			try LinkGroup(
				linkId: "chatgpt-link",
				groupId: "group-github",
				assignmentType: AssignmentType.manualInclude.rawValue
			).insert(db)
			try LinkGroup(
				linkId: "chatgpt-link",
				groupId: "group-starred",
				assignmentType: AssignmentType.manualInclude.rawValue
			).insert(db)
		}

		try await GroupClassifier(database: database).reclassify(ReclassificationRequest())

		let assignments = try await database.writer.read { db in
			try LinkGroup
				.order(Column("linkId"), Column("groupId"))
				.fetchAll(db)
		}
		let keys = Set(assignments.map { "\($0.linkId):\($0.groupId):\($0.assignmentType)" })

		XCTAssertTrue(keys.contains("chatgpt-link:group-ai-chat:rule"))
		XCTAssertFalse(keys.contains("chatgpt-link:group-ai:rule"))
		XCTAssertFalse(keys.contains("chatgpt-link:group-design-webdev:rule"))
		XCTAssertFalse(keys.contains("chatgpt-link:group-svelte:rule"))
		XCTAssertFalse(keys.contains("chatgpt-link:group-github:manualInclude"))
		XCTAssertTrue(keys.contains("chatgpt-link:group-starred:manualInclude"))
		XCTAssertTrue(keys.contains("claude-design-link:group-ai-chat:rule"))
		XCTAssertFalse(keys.contains("claude-design-link:group-ai:rule"))
		XCTAssertFalse(keys.contains("claude-design-link:group-design-webdev:rule"))
		XCTAssertTrue(keys.contains("twitter-link:group-twitter:rule"))
		XCTAssertFalse(keys.contains("twitter-link:group-ai:rule"))
		XCTAssertTrue(keys.contains("chatgpt-redirect-link:group-ai-chat:rule"))
		XCTAssertFalse(keys.contains("chatgpt-redirect-link:group-ai:rule"))
		XCTAssertTrue(keys.contains("chatgpt-title-link:group-ai-chat:rule"))
		XCTAssertFalse(keys.contains("chatgpt-title-link:group-ai:rule"))
		XCTAssertTrue(keys.contains("linkedin-link:group-social:rule"))
		XCTAssertTrue(keys.contains("instagram-link:group-social:rule"))
		XCTAssertTrue(keys.contains("facebook-link:group-social:rule"))
	}
}

private func rulesJSON(_ rules: [GroupRule]) throws -> String {
	let encoder = JSONEncoder()
	encoder.outputFormatting = [.sortedKeys]
	return try String(decoding: encoder.encode(rules), as: UTF8.self)
}
