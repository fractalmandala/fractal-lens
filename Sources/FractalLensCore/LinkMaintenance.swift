import Foundation
import GRDB

public struct LinkMaintenanceService: Sendable {
	private let database: FractalLensDatabase
	private let normalizer: URLNormalizer

	public init(database: FractalLensDatabase, normalizer: URLNormalizer = URLNormalizer()) {
		self.database = database
		self.normalizer = normalizer
	}

	@discardableResult
	public func mergeDuplicateCanonicalLinks() async throws -> Int {
		try await database.writer.write { db in
			let links = try Link.fetchAll(db)
			let groups = Dictionary(grouping: links) { link in
				canonicalURL(for: link)
			}

			var mergedCount = 0
			for (canonical, duplicateLinks) in groups where duplicateLinks.count > 1 {
				mergedCount += try merge(duplicateLinks, canonical: canonical, db: db)
			}
			return mergedCount
		}
	}

	private func canonicalURL(for link: Link) -> String {
		if let normalized = try? normalizer.normalize(originalURL: link.originalUrl) {
			return normalized
		}
		if let normalized = try? normalizer.normalize(originalURL: link.normalizedUrl) {
			return normalized
		}
		return link.normalizedUrl
	}

	private func merge(_ links: [Link], canonical: String, db: Database) throws -> Int {
		guard var keeper = selectKeeper(from: links, canonical: canonical) else { return 0 }
		let duplicates = links.filter { $0.id != keeper.id }
		guard !duplicates.isEmpty else { return 0 }

		for duplicate in duplicates {
			keeper = mergedKeeper(keeper, with: duplicate)
			try mergeBrowserSources(from: duplicate.id, into: keeper.id, db: db)
			try mergeGroups(from: duplicate.id, into: keeper.id, db: db)
			try db.execute(
				sql: "UPDATE link_visits SET linkId = ? WHERE linkId = ?",
				arguments: [keeper.id, duplicate.id]
			)
			try db.execute(sql: "DELETE FROM links WHERE id = ?", arguments: [duplicate.id])
		}

		keeper.normalizedUrl = canonical
		keeper.updatedAt = Date()
		try keeper.update(db)
		try refreshSourceBrowsers(linkID: keeper.id, db: db)
		try refreshLinkAggregates(linkID: keeper.id, db: db)
		return duplicates.count
	}

	private func selectKeeper(from links: [Link], canonical: String) -> Link? {
		links.sorted { lhs, rhs in
			if lhs.normalizedUrl == canonical, rhs.normalizedUrl != canonical { return true }
			if rhs.normalizedUrl == canonical, lhs.normalizedUrl != canonical { return false }
			if lhs.manuallyAdded != rhs.manuallyAdded { return lhs.manuallyAdded }
			return (lhs.lastVisitedAt ?? lhs.createdAt) > (rhs.lastVisitedAt ?? rhs.createdAt)
		}.first
	}

	private func mergedKeeper(_ keeper: Link, with duplicate: Link) -> Link {
		var merged = keeper
		merged.originalUrl = merged.originalUrl.isEmpty ? duplicate.originalUrl : merged.originalUrl
		if shouldAdoptText(current: merged.title, currentEdited: merged.titleUserEdited, candidate: duplicate.title, candidateEdited: duplicate.titleUserEdited) {
			merged.title = duplicate.title
			merged.titleUserEdited = duplicate.titleUserEdited
		}
		if shouldAdoptText(current: merged.description, currentEdited: merged.descriptionUserEdited, candidate: duplicate.description, candidateEdited: duplicate.descriptionUserEdited) {
			merged.description = duplicate.description
			merged.descriptionUserEdited = duplicate.descriptionUserEdited
		}
		if shouldAdoptText(current: merged.thumbnail, currentEdited: merged.thumbnailUserEdited, candidate: duplicate.thumbnail, candidateEdited: duplicate.thumbnailUserEdited) {
			merged.thumbnail = duplicate.thumbnail
			merged.thumbnailUserEdited = duplicate.thumbnailUserEdited
		}
		merged.isStarred = merged.isStarred || duplicate.isStarred
		merged.groupAssignmentUserEdited = merged.groupAssignmentUserEdited || duplicate.groupAssignmentUserEdited
		merged.manuallyAdded = merged.manuallyAdded || duplicate.manuallyAdded
		merged.createdAt = min(merged.createdAt, duplicate.createdAt)
		return merged
	}

	private func shouldAdoptText(current: String?, currentEdited: Bool, candidate: String?, candidateEdited: Bool) -> Bool {
		let currentValue = current?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
		let candidateValue = candidate?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
		guard !candidateValue.isEmpty else { return false }
		if currentValue.isEmpty { return true }
		return !currentEdited && candidateEdited
	}

	private func mergeBrowserSources(from duplicateID: String, into keeperID: String, db: Database) throws {
		let rows = try BrowserSource
			.filter(Column("linkId") == duplicateID)
			.fetchAll(db)
		for row in rows {
			try db.execute(
				sql: """
				INSERT INTO browser_sources (linkId, browser, sourceKind, firstSeenAt, lastSeenAt)
				VALUES (?, ?, ?, ?, ?)
				ON CONFLICT(linkId, browser, sourceKind) DO UPDATE SET
					firstSeenAt = MIN(browser_sources.firstSeenAt, excluded.firstSeenAt),
					lastSeenAt = MAX(browser_sources.lastSeenAt, excluded.lastSeenAt)
				""",
				arguments: [keeperID, row.browser, row.sourceKind, row.firstSeenAt, row.lastSeenAt]
			)
		}
		try db.execute(sql: "DELETE FROM browser_sources WHERE linkId = ?", arguments: [duplicateID])
	}

	private func mergeGroups(from duplicateID: String, into keeperID: String, db: Database) throws {
		let rows = try LinkGroup
			.filter(Column("linkId") == duplicateID)
			.fetchAll(db)
		for row in rows {
			let existing = try LinkGroup
				.filter(Column("linkId") == keeperID && Column("groupId") == row.groupId)
				.fetchOne(db)
			if let existing {
				try db.execute(
					sql: """
					UPDATE link_groups
					SET assignmentType = ?, pinnedToTop = ?, updatedAt = ?
					WHERE linkId = ? AND groupId = ?
					""",
					arguments: [
						preferredAssignment(existing.assignmentType, row.assignmentType),
						existing.pinnedToTop || row.pinnedToTop,
						Date(),
						keeperID,
						row.groupId
					]
				)
			} else {
				try db.execute(
					sql: """
					INSERT INTO link_groups (linkId, groupId, assignmentType, pinnedToTop, createdAt, updatedAt)
					VALUES (?, ?, ?, ?, ?, ?)
					""",
					arguments: [keeperID, row.groupId, row.assignmentType, row.pinnedToTop, row.createdAt, Date()]
				)
			}
		}
		try db.execute(sql: "DELETE FROM link_groups WHERE linkId = ?", arguments: [duplicateID])
	}

	private func preferredAssignment(_ lhs: String, _ rhs: String) -> String {
		let priority = [
			AssignmentType.manualExclude.rawValue: 3,
			AssignmentType.manualInclude.rawValue: 2,
			AssignmentType.rule.rawValue: 1
		]
		return (priority[rhs] ?? 0) > (priority[lhs] ?? 0) ? rhs : lhs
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
}
