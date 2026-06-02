import Foundation

public protocol URLNormalizing: Sendable {
	func normalize(originalURL: String) throws -> String
}

public protocol BrowserImporting: Sendable {
	func sync(_ request: BrowserSyncRequest) async throws -> SyncRun
}

public protocol Classifying: Sendable {
	func reclassify(_ request: ReclassificationRequest) async throws
}

public protocol MetadataFetching: Sendable {
	func fetchMetadata(for url: URL) async throws -> PageMetadata
}

public protocol MarkdownExporting: Sendable {
	func export(_ request: MarkdownExportRequest) async throws -> MarkdownExportResult
}

public protocol ArchiveServicing: Sendable {
	@discardableResult
	func exportArchive(to url: URL) async throws -> URL
	func restoreArchive(from url: URL, mode: ArchiveRestoreMode) async throws
}

public protocol URLSchemeHandling: Sendable {
	func handle(_ url: URL) async throws -> URLSchemeResult
}

public struct BrowserSyncRequest: Equatable, Sendable {
	public var browsers: [SourceBrowser]
	public var includeHistory: Bool
	public var maxRecords: Int?
	public var timeRange: BrowserSyncTimeRange

	public init(
		browsers: [SourceBrowser],
		includeHistory: Bool,
		maxRecords: Int? = nil,
		timeRange: BrowserSyncTimeRange = .total
	) {
		self.browsers = browsers
		self.includeHistory = includeHistory
		self.maxRecords = maxRecords
		self.timeRange = timeRange
	}
}

public enum BrowserSyncTimeRange: String, CaseIterable, Codable, Equatable, Sendable {
	case last7Days
	case last30Days
	case last90Days
	case year2026
	case from2025
	case total

	public var label: String {
		switch self {
		case .last7Days: "Last 7 Days"
		case .last30Days: "Last 30 Days"
		case .last90Days: "Last 90 Days"
		case .year2026: "2026"
		case .from2025: "From 2025"
		case .total: "Total"
		}
	}

	public func dateRange(now: Date = Date(), calendar: Calendar = .fractalLensGregorianUTC) -> ClosedRange<Date>? {
		switch self {
		case .last7Days:
			return now.addingTimeInterval(-7 * 24 * 60 * 60)...now
		case .last30Days:
			return now.addingTimeInterval(-30 * 24 * 60 * 60)...now
		case .last90Days:
			return now.addingTimeInterval(-90 * 24 * 60 * 60)...now
		case .year2026:
			guard let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) else { return nil }
			return start...now
		case .from2025:
			guard let start = calendar.date(from: DateComponents(year: 2025, month: 1, day: 1)) else { return nil }
			return start...now
		case .total:
			return nil
		}
	}

	public func contains(_ date: Date, now: Date = Date(), calendar: Calendar = .fractalLensGregorianUTC) -> Bool {
		guard let range = dateRange(now: now, calendar: calendar) else { return true }
		return range.contains(date)
	}
}

public extension Calendar {
	static var fractalLensGregorianUTC: Calendar {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
		return calendar
	}
}

public struct ReclassificationRequest: Equatable, Sendable {
	public var groupIDs: [String]?

	public init(groupIDs: [String]? = nil) {
		self.groupIDs = groupIDs
	}
}

public struct PageMetadata: Equatable, Sendable {
	public var title: String?
	public var description: String?
	public var thumbnail: String?

	public init(title: String? = nil, description: String? = nil, thumbnail: String? = nil) {
		self.title = title
		self.description = description
		self.thumbnail = thumbnail
	}
}

public struct MarkdownExportRequest: Equatable, Sendable {
	public var linkIDs: [String]
	public var downloadImages: Bool

	public init(linkIDs: [String], downloadImages: Bool = false) {
		self.linkIDs = linkIDs
		self.downloadImages = downloadImages
	}
}

public struct MarkdownExportResult: Equatable, Sendable {
	public var exportedFileURLs: [URL]

	public init(exportedFileURLs: [URL]) {
		self.exportedFileURLs = exportedFileURLs
	}
}
