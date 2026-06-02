import Foundation
import GRDB

public struct URLSchemeAddRequest: Equatable, Sendable {
	public var url: String
	public var title: String
	public var description: String
	public var thumbnail: String
	public var groupName: String?
	public var quick: Bool
	public var starred: Bool

	public init(
		url: String,
		title: String = "",
		description: String = "",
		thumbnail: String = "",
		groupName: String? = nil,
		quick: Bool = false,
		starred: Bool = false
	) {
		self.url = url
		self.title = title
		self.description = description
		self.thumbnail = thumbnail
		self.groupName = groupName
		self.quick = quick
		self.starred = starred
	}
}

public enum URLSchemeResult: Equatable, Sendable {
	case presentAddLink(URLSchemeAddRequest)
	case quickAdded(linkID: String)
	case duplicate(linkID: String)
}

public enum URLSchemeHandlerError: Error, Equatable {
	case unsupportedURL
	case missingURL
}

public struct URLSchemeHandler: URLSchemeHandling, @unchecked Sendable {
	private let database: FractalLensDatabase
	private let normalizer: URLNormalizing
	private let metadataFetcher: (any MetadataFetching)?
	private let classifier: (any Classifying)?
	private let appSettingsStore: AppSettingsStore

	public init(
		database: FractalLensDatabase,
		normalizer: URLNormalizing = URLNormalizer(),
		metadataFetcher: (any MetadataFetching)? = LivePageMetadataFetcher(),
		classifier: (any Classifying)? = nil,
		appSettingsStore: AppSettingsStore = AppSettingsStore()
	) {
		self.database = database
		self.normalizer = normalizer
		self.metadataFetcher = metadataFetcher
		self.classifier = classifier
		self.appSettingsStore = appSettingsStore
	}

	public func handle(_ url: URL) async throws -> URLSchemeResult {
		let request = try parse(url)
		guard request.quick else {
			return .presentAddLink(request)
		}
		let result = try await quickAdd(request)
		if let groupName = request.groupName?.trimmingCharacters(in: .whitespacesAndNewlines), !groupName.isEmpty {
			var settings = appSettingsStore.load()
			settings.lastExtensionGroupName = groupName
			try? appSettingsStore.save(settings)
		}
		return result
	}

	private func parse(_ url: URL) throws -> URLSchemeAddRequest {
		guard url.scheme == "fractallens", url.host == "add" else {
			throw URLSchemeHandlerError.unsupportedURL
		}
		let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
		func value(_ name: String) -> String {
			items.first { $0.name == name }?.value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
		}
		let originalURL = value("url")
		guard !originalURL.isEmpty else {
			throw URLSchemeHandlerError.missingURL
		}
		return URLSchemeAddRequest(
			url: originalURL,
			title: value("title"),
			description: value("description"),
			thumbnail: value("thumbnail"),
			groupName: value("group").nilIfEmpty,
			quick: value("quick").boolValue,
			starred: value("starred").boolValue
		)
	}

	private func quickAdd(_ request: URLSchemeAddRequest) async throws -> URLSchemeResult {
		let normalized = try normalizer.normalize(originalURL: request.url)
		let now = Date()
		let targetsStarred = request.starred || request.groupName?.localizedCaseInsensitiveCompare("Starred") == .orderedSame
		let writeResult = try await database.writer.write { db -> (linkID: String, duplicate: Bool) in
			try DeletedURL.deleteOne(db, key: normalized)
			let selectedGroupID = try groupID(named: request.groupName, db: db)
			if var existing = try Link.filter(Column("normalizedUrl") == normalized).fetchOne(db) {
				existing.originalUrl = request.url
				apply(request, starred: targetsStarred, to: &existing, now: now)
				try existing.update(db)
				try applyGroups(linkID: existing.id, selectedGroupID: selectedGroupID, starred: targetsStarred, db: db)
				return (existing.id, true)
			}
			var link = Link(
				originalUrl: request.url,
				normalizedUrl: normalized,
				title: request.title,
				description: request.description.nilIfEmpty,
				thumbnail: request.thumbnail.nilIfEmpty,
				isStarred: targetsStarred,
				titleUserEdited: !request.title.isEmpty,
				descriptionUserEdited: !request.description.isEmpty,
				thumbnailUserEdited: !request.thumbnail.isEmpty,
				manuallyAdded: true,
				createdAt: now,
				updatedAt: now
			)
			if link.title.isEmpty {
				link.title = request.url
			}
			try link.insert(db)
			try applyGroups(linkID: link.id, selectedGroupID: selectedGroupID, starred: targetsStarred, db: db)
			return (link.id, false)
		}
		if let metadataFetcher, let url = URL(string: request.url) {
			if let metadata = try? await metadataFetcher.fetchMetadata(for: url) {
				try await LinkMetadataService(database: database).apply(metadata, toLinkID: writeResult.linkID)
			}
		}
		try await classifier?.reclassify(ReclassificationRequest())
		if writeResult.duplicate {
			return .duplicate(linkID: writeResult.linkID)
		}
		return .quickAdded(linkID: writeResult.linkID)
	}

	private func groupID(named groupName: String?, db: Database) throws -> String {
		let fallback = try FractalGroup
			.filter(Column("id") == "group-other")
			.fetchOne(db)?
			.id ?? "group-other"
		guard let groupName = groupName?.trimmingCharacters(in: .whitespacesAndNewlines), !groupName.isEmpty else {
			return fallback
		}
		if groupName.localizedCaseInsensitiveCompare("starred") == .orderedSame {
			return fallback
		}
		return try FractalGroup
			.filter(Column("name").collating(.nocase) == groupName)
			.fetchOne(db)?
			.id ?? fallback
	}

	private func apply(_ request: URLSchemeAddRequest, starred: Bool, to link: inout Link, now: Date) {
		if !request.title.isEmpty {
			link.title = request.title
			link.titleUserEdited = true
		}
		if !request.description.isEmpty {
			link.description = request.description
			link.descriptionUserEdited = true
		}
		if !request.thumbnail.isEmpty {
			link.thumbnail = request.thumbnail
			link.thumbnailUserEdited = true
		}
		if starred {
			link.isStarred = true
		}
		link.manuallyAdded = true
		link.updatedAt = now
	}

	private func applyGroups(linkID: String, selectedGroupID: String, starred: Bool, db: Database) throws {
		let now = Date()
		try db.execute(
			sql: """
			INSERT INTO link_groups (linkId, groupId, assignmentType, createdAt, updatedAt)
			VALUES (?, ?, 'manualInclude', ?, ?)
			ON CONFLICT(linkId, groupId) DO UPDATE SET assignmentType = 'manualInclude', updatedAt = excluded.updatedAt
			""",
			arguments: [linkID, selectedGroupID, now, now]
		)
		if starred {
			try db.execute(
				sql: """
				INSERT INTO link_groups (linkId, groupId, assignmentType, createdAt, updatedAt)
				VALUES (?, 'group-starred', 'manualInclude', ?, ?)
				ON CONFLICT(linkId, groupId) DO UPDATE SET assignmentType = 'manualInclude', updatedAt = excluded.updatedAt
				""",
				arguments: [linkID, now, now]
			)
		}
	}
}

private extension String {
	var nilIfEmpty: String? {
		isEmpty ? nil : self
	}

	var boolValue: Bool {
		switch lowercased() {
		case "1", "true", "yes", "y":
			return true
		default:
			return false
		}
	}
}
