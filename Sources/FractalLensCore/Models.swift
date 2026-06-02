import Foundation
import GRDB

public enum AssignmentType: String, Codable, CaseIterable, Sendable {
	case rule
	case manualInclude
	case manualExclude
}

public enum SourceBrowser: String, Codable, CaseIterable, Sendable {
	case chrome = "Chrome"
	case brave = "Brave"
	case helium = "Helium"
}

public enum SourceKind: String, Codable, CaseIterable, Sendable {
	case history
	case bookmark
	case manual
	case `extension`
}

public enum SyncRunStatus: String, Codable, CaseIterable, Sendable {
	case running
	case succeeded
	case failed
	case cancelled
}

public struct Link: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
	public static let databaseTableName = "links"

	public var id: String
	public var originalUrl: String
	public var normalizedUrl: String
	public var title: String
	public var description: String?
	public var thumbnail: String?
	public var isStarred: Bool
	public var firstVisitedAt: Date?
	public var lastVisitedAt: Date?
	public var visitCount: Int
	public var sourceBrowsers: String
	public var titleUserEdited: Bool
	public var descriptionUserEdited: Bool
	public var thumbnailUserEdited: Bool
	public var groupAssignmentUserEdited: Bool
	public var manuallyAdded: Bool
	public var createdAt: Date
	public var updatedAt: Date

	public init(
		id: String = UUID().uuidString,
		originalUrl: String,
		normalizedUrl: String,
		title: String = "",
		description: String? = nil,
		thumbnail: String? = nil,
		isStarred: Bool = false,
		firstVisitedAt: Date? = nil,
		lastVisitedAt: Date? = nil,
		visitCount: Int = 0,
		sourceBrowsers: String = "[]",
		titleUserEdited: Bool = false,
		descriptionUserEdited: Bool = false,
		thumbnailUserEdited: Bool = false,
		groupAssignmentUserEdited: Bool = false,
		manuallyAdded: Bool = false,
		createdAt: Date = Date(),
		updatedAt: Date = Date()
	) {
		self.id = id
		self.originalUrl = originalUrl
		self.normalizedUrl = normalizedUrl
		self.title = title
		self.description = description
		self.thumbnail = thumbnail
		self.isStarred = isStarred
		self.firstVisitedAt = firstVisitedAt
		self.lastVisitedAt = lastVisitedAt
		self.visitCount = visitCount
		self.sourceBrowsers = sourceBrowsers
		self.titleUserEdited = titleUserEdited
		self.descriptionUserEdited = descriptionUserEdited
		self.thumbnailUserEdited = thumbnailUserEdited
		self.groupAssignmentUserEdited = groupAssignmentUserEdited
		self.manuallyAdded = manuallyAdded
		self.createdAt = createdAt
		self.updatedAt = updatedAt
	}
}

public struct LinkVisit: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
	public static let databaseTableName = "link_visits"

	public var id: String
	public var linkId: String
	public var visitedAt: Date
	public var sourceBrowser: String
	public var sourceKind: String
	public var sourceVisitId: String?
	public var createdAt: Date

	public init(
		id: String = UUID().uuidString,
		linkId: String,
		visitedAt: Date,
		sourceBrowser: String,
		sourceKind: String,
		sourceVisitId: String? = nil,
		createdAt: Date = Date()
	) {
		self.id = id
		self.linkId = linkId
		self.visitedAt = visitedAt
		self.sourceBrowser = sourceBrowser
		self.sourceKind = sourceKind
		self.sourceVisitId = sourceVisitId
		self.createdAt = createdAt
	}
}

public struct LinkGroup: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
	public static let databaseTableName = "link_groups"

	public var linkId: String
	public var groupId: String
	public var assignmentType: String
	public var pinnedToTop: Bool
	public var createdAt: Date
	public var updatedAt: Date

	public init(
		linkId: String,
		groupId: String,
		assignmentType: String,
		pinnedToTop: Bool = false,
		createdAt: Date = Date(),
		updatedAt: Date = Date()
	) {
		self.linkId = linkId
		self.groupId = groupId
		self.assignmentType = assignmentType
		self.pinnedToTop = pinnedToTop
		self.createdAt = createdAt
		self.updatedAt = updatedAt
	}
}

public struct FractalGroup: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
	public static let databaseTableName = "groups"

	public var id: String
	public var name: String
	public var description: String?
	public var logic: String?
	public var whitelist: String
	public var blacklist: String
	public var color: String
	public var preferredBrowser: String?
	public var isBuiltIn: Bool
	public var isSpecial: Bool
	public var sortOrder: Int
	public var createdAt: Date
	public var updatedAt: Date

	public init(
		id: String = UUID().uuidString,
		name: String,
		description: String? = nil,
		logic: String? = nil,
		whitelist: String = "[]",
		blacklist: String = "[]",
		color: String,
		preferredBrowser: String? = nil,
		isBuiltIn: Bool = false,
		isSpecial: Bool = false,
		sortOrder: Int = 0,
		createdAt: Date = Date(),
		updatedAt: Date = Date()
	) {
		self.id = id
		self.name = name
		self.description = description
		self.logic = logic
		self.whitelist = whitelist
		self.blacklist = blacklist
		self.color = color
		self.preferredBrowser = preferredBrowser
		self.isBuiltIn = isBuiltIn
		self.isSpecial = isSpecial
		self.sortOrder = sortOrder
		self.createdAt = createdAt
		self.updatedAt = updatedAt
	}
}

public struct DeletedURL: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
	public static let databaseTableName = "deleted_urls"

	public var normalizedUrl: String
	public var originalUrl: String?
	public var deletedAt: Date

	public init(normalizedUrl: String, originalUrl: String? = nil, deletedAt: Date = Date()) {
		self.normalizedUrl = normalizedUrl
		self.originalUrl = originalUrl
		self.deletedAt = deletedAt
	}
}

public struct BrowserSource: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
	public static let databaseTableName = "browser_sources"

	public var linkId: String
	public var browser: String
	public var sourceKind: String
	public var firstSeenAt: Date
	public var lastSeenAt: Date

	public init(
		linkId: String,
		browser: String,
		sourceKind: String,
		firstSeenAt: Date = Date(),
		lastSeenAt: Date = Date()
	) {
		self.linkId = linkId
		self.browser = browser
		self.sourceKind = sourceKind
		self.firstSeenAt = firstSeenAt
		self.lastSeenAt = lastSeenAt
	}
}

public struct FractalTheme: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
	public static let databaseTableName = "themes"

	public var id: String
	public var name: String
	public var type: String
	public var tokens: String
	public var createdAt: Date
	public var updatedAt: Date

	public init(
		id: String = UUID().uuidString,
		name: String,
		type: String,
		tokens: String,
		createdAt: Date = Date(),
		updatedAt: Date = Date()
	) {
		self.id = id
		self.name = name
		self.type = type
		self.tokens = tokens
		self.createdAt = createdAt
		self.updatedAt = updatedAt
	}
}

public struct SyncRun: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
	public static let databaseTableName = "sync_runs"

	public var id: String
	public var startedAt: Date
	public var finishedAt: Date?
	public var status: String
	public var browser: String?
	public var importedCount: Int
	public var errorMessage: String?

	public init(
		id: String = UUID().uuidString,
		startedAt: Date = Date(),
		finishedAt: Date? = nil,
		status: String,
		browser: String? = nil,
		importedCount: Int = 0,
		errorMessage: String? = nil
	) {
		self.id = id
		self.startedAt = startedAt
		self.finishedAt = finishedAt
		self.status = status
		self.browser = browser
		self.importedCount = importedCount
		self.errorMessage = errorMessage
	}
}
