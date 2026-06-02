import Foundation
import GRDB

public struct LinkListItem: Equatable, Identifiable, Sendable {
	public var id: String
	public var title: String
	public var url: String
	public var description: String?
	public var thumbnail: String?
	public var lastVisitedAt: Date?
	public var visitCount: Int
	public var isStarred: Bool
	public var isPinnedToTop: Bool
	public var groupIDs: [String]
	public var groupNames: [String]
	public var groupColors: [String]

	public init(
		id: String,
		title: String,
		url: String,
		description: String?,
		thumbnail: String?,
		lastVisitedAt: Date?,
		visitCount: Int,
		isStarred: Bool,
		isPinnedToTop: Bool = false,
		groupIDs: [String] = [],
		groupNames: [String],
		groupColors: [String] = []
	) {
		self.id = id
		self.title = title
		self.url = url
		self.description = description
		self.thumbnail = thumbnail
		self.lastVisitedAt = lastVisitedAt
		self.visitCount = visitCount
		self.isStarred = isStarred
		self.isPinnedToTop = isPinnedToTop
		self.groupIDs = groupIDs
		self.groupNames = groupNames
		self.groupColors = groupColors
	}
}

public struct SidebarGroupItem: Equatable, Identifiable, Sendable {
	public var id: String
	public var name: String
	public var description: String?
	public var logic: String?
	public var whitelist: String
	public var blacklist: String
	public var color: String
	public var preferredBrowser: String?
	public var isSpecial: Bool
	public var sortOrder: Int
	public var linkCount: Int
}

public struct TimeSection: Equatable, Identifiable, Sendable {
	public var id: String { title }
	public var title: String
	public var links: [LinkListItem]

	public init(title: String, links: [LinkListItem]) {
		self.title = title
		self.links = links
	}
}

public struct GlobalSearchSection: Equatable, Identifiable, Sendable {
	public var id: String { title }
	public var title: String
	public var links: [LinkListItem]

	public init(title: String, links: [LinkListItem]) {
		self.title = title
		self.links = links
	}
}

public struct AppContentStore: Sendable {
	private let database: FractalLensDatabase
	private let calendar: Calendar

	public init(database: FractalLensDatabase, calendar: Calendar = Calendar.current) {
		self.database = database
		self.calendar = calendar
	}

	public func sidebarGroups() async throws -> [SidebarGroupItem] {
		try await database.writer.read { db in
			let groups = try FractalGroup.order(Column("sortOrder")).fetchAll(db)
			return try groups.map { group in
				let count = try Int.fetchOne(
					db,
					sql: """
					SELECT COUNT(DISTINCT linkId)
					FROM link_groups
					WHERE groupId = ? AND assignmentType IN ('rule', 'manualInclude')
					""",
					arguments: [group.id]
				) ?? 0
				return SidebarGroupItem(
					id: group.id,
					name: group.name,
					description: group.description,
					logic: group.logic,
					whitelist: group.whitelist,
					blacklist: group.blacklist,
					color: group.color,
					preferredBrowser: group.preferredBrowser,
					isSpecial: group.isSpecial,
					sortOrder: group.sortOrder,
					linkCount: count
				)
			}
		}
	}

	public func historyLinks(limit: Int) async throws -> [LinkListItem] {
		try await historyLinks(limit: limit, offset: 0, search: nil)
	}

	public func historyLinkCount() async throws -> Int {
		try await database.writer.read { db in
			try Link.fetchCount(db)
		}
	}

	public func historyLinks(limit: Int, offset: Int, search: String?) async throws -> [LinkListItem] {
		try await database.writer.read { db in
			let links = try Link
				.order(Column("lastVisitedAt").desc, Column("updatedAt").desc)
				.fetchAll(db)
			return try page(
				links.map { try item(for: $0, db: db) },
				limit: limit,
				offset: offset,
				search: search
			)
		}
	}

	public func links(inGroupID groupID: String, limit: Int) async throws -> [LinkListItem] {
		try await links(inGroupID: groupID, limit: limit, offset: 0, search: nil)
	}

	public func links(inGroupID groupID: String, limit: Int, offset: Int, search: String?) async throws -> [LinkListItem] {
		try await database.writer.read { db in
			let rows = try Row.fetchAll(
				db,
				sql: """
				SELECT links.*, link_groups.pinnedToTop
				FROM links
				JOIN link_groups ON link_groups.linkId = links.id
				WHERE link_groups.groupId = ?
					AND link_groups.assignmentType IN ('rule', 'manualInclude')
				ORDER BY link_groups.pinnedToTop DESC, links.title COLLATE NOCASE ASC, links.lastVisitedAt DESC, links.updatedAt DESC
				""",
				arguments: [groupID]
			)
			let items = try rows.map { row in
				let link = try Link(row: row)
				let pinned: Bool = row["pinnedToTop"]
				return try item(for: link, pinned: pinned, db: db)
			}
			return page(items, limit: limit, offset: offset, search: search)
		}
	}

	public func globalSearch(query: String, limitPerSection: Int = 100) async throws -> [GlobalSearchSection] {
		let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return [] }

		return try await database.writer.read { db in
			let allLinks = try Link
				.order(Column("lastVisitedAt").desc, Column("updatedAt").desc)
				.fetchAll(db)
			let historyMatches = try allLinks
				.map { try item(for: $0, db: db) }
				.filter { matchesSearch(trimmed, item: $0) }
				.prefix(limitPerSection)
			var sections: [GlobalSearchSection] = []
			if !historyMatches.isEmpty {
				sections.append(GlobalSearchSection(title: "History", links: Array(historyMatches)))
			}

			let groups = try FractalGroup.order(Column("sortOrder")).fetchAll(db)
			for group in groups {
				let rows = try Row.fetchAll(
					db,
					sql: """
					SELECT links.*, link_groups.pinnedToTop
					FROM links
					JOIN link_groups ON link_groups.linkId = links.id
					WHERE link_groups.groupId = ?
						AND link_groups.assignmentType IN ('rule', 'manualInclude')
					ORDER BY links.lastVisitedAt DESC, links.updatedAt DESC
					""",
					arguments: [group.id]
				)
				let matches = try rows
					.map { row in
						let link = try Link(row: row)
						let pinned: Bool = row["pinnedToTop"]
						return try item(for: link, pinned: pinned, db: db)
					}
					.filter { matchesSearch(trimmed, item: $0) }
					.prefix(limitPerSection)
				if !matches.isEmpty {
					sections.append(GlobalSearchSection(title: group.name, links: Array(matches)))
				}
			}
			return sections
		}
	}

	public func timeSections(now: Date = Date()) async throws -> [TimeSection] {
		let visitsBySection = try await database.writer.read { db in
			let rows = try Row.fetchAll(
				db,
				sql: """
				SELECT DISTINCT linkId, visitedAt
				FROM link_visits
				ORDER BY visitedAt DESC
				"""
			)
			var buckets: [String: Set<String>] = [:]
			for row in rows {
				let linkID: String = row["linkId"]
				let visitedAt: Date = row["visitedAt"]
				buckets[sectionTitle(for: visitedAt, now: now), default: []].insert(linkID)
			}
			return buckets
		}

		let orderedTitles = orderedSectionTitles(Array(visitsBySection.keys), now: now)
		return try await database.writer.read { db in
			try orderedTitles.map { title in
				let ids = visitsBySection[title, default: []]
				let links = try ids.compactMap { id in
					try Link.fetchOne(db, key: id).map { try item(for: $0, db: db) }
				}
				.sorted { ($0.lastVisitedAt ?? .distantPast) > ($1.lastVisitedAt ?? .distantPast) }
				return TimeSection(title: title, links: links)
			}
		}
	}

	private func item(for link: Link, pinned: Bool = false, db: Database) throws -> LinkListItem {
		LinkListItem(
			id: link.id,
			title: link.title.isEmpty ? link.normalizedUrl : link.title,
			url: link.originalUrl,
			description: link.description,
			thumbnail: link.thumbnail,
			lastVisitedAt: link.lastVisitedAt,
			visitCount: link.visitCount,
			isStarred: link.isStarred,
			isPinnedToTop: pinned,
			groupIDs: try groupIDs(for: link.id, db: db),
			groupNames: try groupNames(for: link.id, db: db),
			groupColors: try groupColors(for: link.id, db: db)
		)
	}

	private func groupIDs(for linkID: String, db: Database) throws -> [String] {
		try String.fetchAll(
			db,
			sql: """
			SELECT groups.id
			FROM groups
			JOIN link_groups ON link_groups.groupId = groups.id
			WHERE link_groups.linkId = ?
				AND link_groups.assignmentType IN ('rule', 'manualInclude')
			ORDER BY groups.sortOrder
			""",
			arguments: [linkID]
		)
	}

	private func page(_ items: [LinkListItem], limit: Int, offset: Int, search: String?) -> [LinkListItem] {
		let filtered = items.filter { matchesSearch(search, item: $0) }
		guard limit > 0 else { return [] }
		let start = Swift.max(0, offset)
		guard start < filtered.count else { return [] }
		let end = Swift.min(filtered.count, start + limit)
		return Array(filtered[start..<end])
	}

	private func matchesSearch(_ query: String?, item: LinkListItem) -> Bool {
		guard let query = query?.trimmingCharacters(in: .whitespacesAndNewlines), !query.isEmpty else {
			return true
		}
		return [item.title, item.url, item.description ?? ""].contains { value in
			let lowerValue = value.lowercased()
			let lowerQuery = query.lowercased()
			return lowerValue.contains(lowerQuery) || fuzzyContains(lowerQuery, in: lowerValue)
		}
	}

	private func fuzzyContains(_ query: String, in value: String) -> Bool {
		var valueIterator = value.makeIterator()
		for queryCharacter in query {
			var found = false
			while let valueCharacter = valueIterator.next() {
				if valueCharacter == queryCharacter {
					found = true
					break
				}
			}
			if !found { return false }
		}
		return true
	}

	private func groupNames(for linkID: String, db: Database) throws -> [String] {
		try String.fetchAll(
			db,
			sql: """
			SELECT groups.name
			FROM groups
			JOIN link_groups ON link_groups.groupId = groups.id
			WHERE link_groups.linkId = ?
				AND link_groups.assignmentType IN ('rule', 'manualInclude')
			ORDER BY groups.sortOrder
			""",
			arguments: [linkID]
		)
	}

	private func groupColors(for linkID: String, db: Database) throws -> [String] {
		try String.fetchAll(
			db,
			sql: """
			SELECT groups.color
			FROM groups
			JOIN link_groups ON link_groups.groupId = groups.id
			WHERE link_groups.linkId = ?
				AND link_groups.assignmentType IN ('rule', 'manualInclude')
			ORDER BY groups.sortOrder
			""",
			arguments: [linkID]
		)
	}

	private func sectionTitle(for date: Date, now: Date) -> String {
		if calendar.isDate(date, inSameDayAs: now) {
			return "Today's Links"
		}
		if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
		   calendar.isDate(date, inSameDayAs: yesterday) {
			return "Yesterday's Links"
		}
		if calendar.component(.yearForWeekOfYear, from: date) == calendar.component(.yearForWeekOfYear, from: now),
		   calendar.component(.weekOfYear, from: date) == calendar.component(.weekOfYear, from: now) {
			return "This Week"
		}
		if calendar.component(.year, from: date) == calendar.component(.year, from: now),
		   calendar.component(.month, from: date) == calendar.component(.month, from: now) {
			return "This Month"
		}
		return "Links \(calendar.component(.year, from: date))"
	}

	private func orderedSectionTitles(_ titles: [String], now: Date) -> [String] {
		let currentYear = calendar.component(.year, from: now)
		return titles.sorted { lhs, rhs in
			sectionRank(lhs, currentYear: currentYear) < sectionRank(rhs, currentYear: currentYear)
		}
	}

	private func sectionRank(_ title: String, currentYear: Int) -> Int {
		switch title {
		case "Today's Links": return 0
		case "Yesterday's Links": return 1
		case "This Week": return 2
		case "This Month": return 3
		default:
			if title.hasPrefix("Links "),
			   let year = Int(title.replacingOccurrences(of: "Links ", with: "")) {
				return 4 + (currentYear - year)
			}
			return Int.max
		}
	}
}
