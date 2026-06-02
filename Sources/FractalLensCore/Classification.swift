import Foundation
import GRDB

public struct ReclassificationProgress: Equatable, Sendable {
	public var processedLinks: Int
	public var totalLinks: Int
	public var message: String

	public init(processedLinks: Int, totalLinks: Int, message: String) {
		self.processedLinks = processedLinks
		self.totalLinks = totalLinks
		self.message = message
	}
}

public struct GroupRuleMatcher: Sendable {
	public init() {}

	public func matches(_ rule: GroupRule, link: Link) -> Bool {
		switch rule.kind {
		case .domain:
			return targetValues(for: rule.target, link: link).contains { value in
				hostMatches(rule.value, in: value)
			}
		case .substring:
			return targetValues(for: rule.target, link: link).contains { value in
				value.contains(rule.value)
			}
		case .keyword:
			return targetValues(for: rule.target, link: link).contains { value in
				keywordMatches(rule.value, in: value)
			}
		}
	}

	public func matches(whitelist: [GroupRule], blacklist: [GroupRule], link: Link) -> Bool {
		if blacklist.contains(where: { matches($0, link: link) }) {
			return false
		}
		guard !whitelist.isEmpty else { return false }
		return whitelist.contains(where: { matches($0, link: link) })
	}

	private func targetValues(for target: RuleTarget, link: Link) -> [String] {
		switch target {
		case .url:
			return [link.originalUrl, link.normalizedUrl]
		case .title:
			return [link.title]
		case .description:
			return [link.description ?? ""]
		case .all:
			return [link.originalUrl, link.normalizedUrl, link.title, link.description ?? ""]
		}
	}

	private func hostMatches(_ domain: String, in value: String) -> Bool {
		let host: String?
		if let url = URL(string: value), let urlHost = url.host {
			host = urlHost
		} else {
			host = URL(string: "https://\(value)")?.host
		}
		guard let host else { return false }
		return host == domain || host.hasSuffix(".\(domain)")
	}

	private func keywordMatches(_ keyword: String, in value: String) -> Bool {
		let keywordTokens = tokens(in: keyword)
		guard !keywordTokens.isEmpty else { return false }
		let valueTokens = tokens(in: value)
		guard valueTokens.count >= keywordTokens.count else { return false }
		if keywordTokens.count == 1 {
			return valueTokens.contains(keywordTokens[0])
		}
		for start in 0...(valueTokens.count - keywordTokens.count) {
			if Array(valueTokens[start..<(start + keywordTokens.count)]) == keywordTokens {
				return true
			}
		}
		return false
	}

	private func tokens(in value: String) -> [String] {
		var tokens: [String] = []
		var current = ""
		for scalar in value.unicodeScalars {
			if CharacterSet.alphanumerics.contains(scalar) {
				current.unicodeScalars.append(scalar)
			} else if !current.isEmpty {
				tokens.append(current)
				current = ""
			}
		}
		if !current.isEmpty {
			tokens.append(current)
		}
		return tokens
	}
}

public struct GroupClassifier: Classifying, @unchecked Sendable {
	private let database: FractalLensDatabase
	private let matcher: GroupRuleMatcher
	private let progress: (@Sendable (ReclassificationProgress) -> Void)?
	private let decoder: JSONDecoder

	public init(
		database: FractalLensDatabase,
		matcher: GroupRuleMatcher = GroupRuleMatcher(),
		progress: (@Sendable (ReclassificationProgress) -> Void)? = nil
	) {
		self.database = database
		self.matcher = matcher
		self.progress = progress
		decoder = JSONDecoder()
	}

	public func reclassify(_ request: ReclassificationRequest = ReclassificationRequest()) async throws {
		let snapshot = try await database.writer.read { db in
			ClassificationSnapshot(
				links: try Link.fetchAll(db),
				groups: try FractalGroup.order(Column("sortOrder")).fetchAll(db),
				assignments: try LinkGroup.fetchAll(db)
			)
		}
		let starredID = snapshot.groups.first { $0.id == "group-starred" || $0.name == "Starred" }?.id
		guard let otherID = snapshot.groups.first(where: { $0.id == "group-other" || $0.name == "Other" })?.id else {
			return
		}
		let normalGroups = snapshot.groups.filter { group in
			group.id != starredID && group.id != otherID && !group.isSpecial
		}
		let assignmentsByLinkGroup = Dictionary(
			uniqueKeysWithValues: snapshot.assignments.map { ("\($0.linkId)|\($0.groupId)", $0) }
		)
		let total = snapshot.links.count

		for (index, link) in snapshot.links.enumerated() {
			try Task.checkCancellation()
			let matchedRuleGroupIDs = try normalGroups.compactMap { group -> String? in
				let existing = assignmentsByLinkGroup["\(link.id)|\(group.id)"]
				if existing?.assignmentType == AssignmentType.manualExclude.rawValue {
					return nil
				}
				if existing?.assignmentType == AssignmentType.manualInclude.rawValue {
					return nil
				}
				let whitelist = try decodeRules(group.whitelist)
				let blacklist = try decodeRules(group.blacklist)
				return matcher.matches(whitelist: whitelist, blacklist: blacklist, link: link) ? group.id : nil
			}
			let desiredRuleGroupIDs = exclusiveRuleGroupIDs(from: Set(matchedRuleGroupIDs))

			try await database.writer.write { db in
				try applyRuleAssignments(
					desiredGroupIDs: desiredRuleGroupIDs,
					normalGroupIDs: Set(normalGroups.map(\.id)),
					linkID: link.id,
					db: db
				)
				try recalculateOther(otherID: otherID, linkID: link.id, db: db)
			}
			progress?(
				ReclassificationProgress(
					processedLinks: index + 1,
					totalLinks: total,
					message: "Classified \(index + 1) of \(total) links"
				)
			)
		}
	}

	private func exclusiveRuleGroupIDs(from groupIDs: Set<String>) -> Set<String> {
		var groupIDs = groupIDs
		if groupIDs.contains("group-ai-chat") {
			return ["group-ai-chat"]
		}
		if groupIDs.contains("group-ai-chat") || groupIDs.contains("group-twitter") {
			groupIDs.remove("group-ai")
		}
		return groupIDs
	}

	private func decodeRules(_ json: String) throws -> [GroupRule] {
		guard !json.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
		return try decoder.decode([GroupRule].self, from: Data(json.utf8))
	}

	private func applyRuleAssignments(
		desiredGroupIDs: Set<String>,
		normalGroupIDs: Set<String>,
		linkID: String,
		db: Database
	) throws {
		let now = Date()
		if desiredGroupIDs.contains("group-ai-chat") {
			try deleteNonAIChatNormalAssignments(linkID: linkID, normalGroupIDs: normalGroupIDs, db: db)
		}
		let currentRuleRows = try LinkGroup
			.filter(Column("linkId") == linkID && Column("assignmentType") == AssignmentType.rule.rawValue)
			.fetchAll(db)
		for row in currentRuleRows where normalGroupIDs.contains(row.groupId) && !desiredGroupIDs.contains(row.groupId) {
			try db.execute(
				sql: "DELETE FROM link_groups WHERE linkId = ? AND groupId = ? AND assignmentType = ?",
				arguments: [linkID, row.groupId, AssignmentType.rule.rawValue]
			)
		}
		for groupID in desiredGroupIDs {
			try db.execute(
				sql: """
				INSERT INTO link_groups (linkId, groupId, assignmentType, createdAt, updatedAt)
				VALUES (?, ?, ?, ?, ?)
				ON CONFLICT(linkId, groupId) DO UPDATE SET
					assignmentType = CASE
						WHEN link_groups.assignmentType IN ('manualInclude', 'manualExclude')
						THEN link_groups.assignmentType
						ELSE excluded.assignmentType
					END,
					updatedAt = excluded.updatedAt
				""",
				arguments: [linkID, groupID, AssignmentType.rule.rawValue, now, now]
			)
		}
	}

	private func deleteNonAIChatNormalAssignments(linkID: String, normalGroupIDs: Set<String>, db: Database) throws {
		for groupID in normalGroupIDs where groupID != "group-ai-chat" {
			try db.execute(
				sql: """
				DELETE FROM link_groups
				WHERE linkId = ?
					AND groupId = ?
					AND assignmentType IN ('rule', 'manualInclude')
				""",
				arguments: [linkID, groupID]
			)
		}
	}

	private func recalculateOther(otherID: String, linkID: String, db: Database) throws {
		let now = Date()
		let otherAssignment = try LinkGroup
			.filter(Column("linkId") == linkID && Column("groupId") == otherID)
			.fetchOne(db)
		if otherAssignment?.assignmentType == AssignmentType.manualExclude.rawValue {
			return
		}

		let nonOtherCount = try Int.fetchOne(
			db,
			sql: """
			SELECT COUNT(*)
			FROM link_groups
			JOIN groups ON groups.id = link_groups.groupId
			WHERE link_groups.linkId = ?
				AND link_groups.groupId != ?
				AND groups.isSpecial = 0
				AND link_groups.assignmentType IN ('rule', 'manualInclude')
			""",
			arguments: [linkID, otherID]
		) ?? 0

		if nonOtherCount == 0 {
			try db.execute(
				sql: """
				INSERT INTO link_groups (linkId, groupId, assignmentType, createdAt, updatedAt)
				VALUES (?, ?, ?, ?, ?)
				ON CONFLICT(linkId, groupId) DO UPDATE SET
					assignmentType = CASE
						WHEN link_groups.assignmentType = 'manualInclude'
						THEN link_groups.assignmentType
						ELSE excluded.assignmentType
					END,
					updatedAt = excluded.updatedAt
				""",
				arguments: [linkID, otherID, AssignmentType.rule.rawValue, now, now]
			)
		} else {
			try db.execute(
				sql: "DELETE FROM link_groups WHERE linkId = ? AND groupId = ? AND assignmentType = ?",
				arguments: [linkID, otherID, AssignmentType.rule.rawValue]
			)
		}
	}

}

private struct ClassificationSnapshot {
	var links: [Link]
	var groups: [FractalGroup]
	var assignments: [LinkGroup]
}
