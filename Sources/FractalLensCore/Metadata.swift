import Foundation
import GRDB
import SwiftSoup

public struct PageMetadataParser: Sendable {
	public init() {}

	public func parse(html: String, pageURL: URL) throws -> PageMetadata {
		let document = try SwiftSoup.parse(html, pageURL.absoluteString)
		let title = firstMetaContent(
			in: document,
			selectors: [
				"meta[property=og:title]",
				"meta[name=twitter:title]"
			]
		) ?? nonEmpty(try? document.title())
		let description = firstMetaContent(
			in: document,
			selectors: [
				"meta[name=description]",
				"meta[property=og:description]",
				"meta[name=twitter:description]"
			]
		)
		let image = firstMetaContent(
			in: document,
			selectors: [
				"meta[property=og:image]",
				"meta[name=twitter:image]",
				"link[rel~=(?i)apple-touch-icon]",
				"link[rel~=(?i)icon]"
			],
			attribute: nil
		)
		let thumbnail = resolve(image, relativeTo: pageURL) ?? faviconURL(for: pageURL)?.absoluteString
		return PageMetadata(title: title, description: description, thumbnail: thumbnail)
	}

	private func firstMetaContent(in document: Document, selectors: [String], attribute: String? = "content") -> String? {
		for selector in selectors {
			guard let element = try? document.select(selector).first() else { continue }
			let preferredAttribute = attribute ?? (selector.hasPrefix("link") ? "href" : "content")
			if let value = nonEmpty(try? element.attr(preferredAttribute)) {
				return value
			}
		}
		return nil
	}

	private func resolve(_ value: String?, relativeTo pageURL: URL) -> String? {
		guard let value = nonEmpty(value) else { return nil }
		return URL(string: value, relativeTo: pageURL)?.absoluteURL.absoluteString
	}

	private func faviconURL(for pageURL: URL) -> URL? {
		guard let scheme = pageURL.scheme, let host = pageURL.host else { return nil }
		var components = URLComponents()
		components.scheme = scheme
		components.host = host
		components.port = pageURL.port
		components.path = "/favicon.ico"
		return components.url
	}

	private func nonEmpty(_ value: String?) -> String? {
		guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
			return nil
		}
		return trimmed
	}
}

public struct LivePageMetadataFetcher: MetadataFetching, Sendable {
	private let parser: PageMetadataParser
	private let timeout: TimeInterval

	public init(parser: PageMetadataParser = PageMetadataParser(), timeout: TimeInterval = 15) {
		self.parser = parser
		self.timeout = timeout
	}

	public func fetchMetadata(for url: URL) async throws -> PageMetadata {
		var request = URLRequest(url: url, timeoutInterval: timeout)
		request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
		request.setValue("FractalLens/1.0", forHTTPHeaderField: "User-Agent")
		let (data, response) = try await URLSession.shared.data(for: request)
		if let http = response as? HTTPURLResponse, !(200..<400).contains(http.statusCode) {
			throw URLError(.badServerResponse)
		}
		guard let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
			throw URLError(.cannotDecodeContentData)
		}
		return try parser.parse(html: html, pageURL: response.url ?? url)
	}
}

public struct LinkMetadataService: Sendable {
	private let database: FractalLensDatabase

	public init(database: FractalLensDatabase) {
		self.database = database
	}

	public func apply(_ metadata: PageMetadata, toLinkID linkID: String) async throws {
		try await database.writer.write { db in
			guard var link = try Link.fetchOne(db, key: linkID) else { return }
			var changed = false
			if !link.titleUserEdited, let title = clean(metadata.title) {
				link.title = title
				changed = true
			}
			if !link.descriptionUserEdited, let description = clean(metadata.description) {
				link.description = description
				changed = true
			}
			if !link.thumbnailUserEdited,
			   let thumbnail = clean(metadata.thumbnail) ?? YouTubeThumbnailResolver.thumbnailURLString(for: link.normalizedUrl) {
				link.thumbnail = thumbnail
				changed = true
			}
			if changed {
				link.updatedAt = Date()
				try link.update(db)
			}
		}
	}

	private func clean(_ value: String?) -> String? {
		guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
			return nil
		}
		return trimmed
	}
}

public enum YouTubeThumbnailResolver {
	public static func thumbnailURLString(for urlString: String) -> String? {
		guard let videoID = videoID(from: urlString) else { return nil }
		return "https://img.youtube.com/vi/\(videoID)/hqdefault.jpg"
	}

	public static func videoID(from urlString: String) -> String? {
		guard let components = URLComponents(string: urlString),
		      let host = components.host?.lowercased() else {
			return nil
		}
		let pathParts = components.path
			.split(separator: "/")
			.map(String.init)

		if host == "youtu.be" {
			return pathParts.first.flatMap(nonEmpty)
		}
		guard host == "youtube.com" || host == "www.youtube.com" || host.hasSuffix(".youtube.com") else {
			return nil
		}
		if components.path == "/watch" || components.path.isEmpty {
			return components.queryItems?.first { $0.name == "v" }?.value.flatMap(nonEmpty)
		}
		if pathParts.first == "shorts" || pathParts.first == "embed" || pathParts.first == "live" {
			return pathParts.dropFirst().first.flatMap(nonEmpty)
		}
		return nil
	}

	private static func nonEmpty(_ value: String) -> String? {
		let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
		return trimmed.isEmpty ? nil : trimmed
	}
}

public struct LinkLibraryService: Sendable {
	private let database: FractalLensDatabase
	private let normalizer: URLNormalizing
	private let metadataFetcher: (any MetadataFetching)?
	private let classifier: (any Classifying)?

	public init(
		database: FractalLensDatabase,
		normalizer: URLNormalizing = URLNormalizer(),
		metadataFetcher: (any MetadataFetching)? = LivePageMetadataFetcher(),
		classifier: (any Classifying)? = nil
	) {
		self.database = database
		self.normalizer = normalizer
		self.metadataFetcher = metadataFetcher
		self.classifier = classifier
	}

	@discardableResult
	public func addManualLink(originalURL: String) async throws -> Link {
		let normalized = try normalizer.normalize(originalURL: originalURL)
		let now = Date()
		let linkID = try await database.writer.write { db -> String in
			try DeletedURL.deleteOne(db, key: normalized)
			if var existing = try Link
				.filter(Column("normalizedUrl") == normalized)
				.fetchOne(db) {
				existing.manuallyAdded = true
				existing.originalUrl = existing.originalUrl.isEmpty ? originalURL : existing.originalUrl
				existing.updatedAt = now
				try existing.update(db)
				return existing.id
			}

			let link = Link(
				originalUrl: originalURL,
				normalizedUrl: normalized,
				manuallyAdded: true,
				createdAt: now,
				updatedAt: now
			)
			try link.insert(db)
			return link.id
		}

		if let metadataFetcher, let url = URL(string: originalURL) {
			if let metadata = try? await metadataFetcher.fetchMetadata(for: url) {
				try await LinkMetadataService(database: database).apply(metadata, toLinkID: linkID)
			}
		}
		try await classifier?.reclassify(ReclassificationRequest())

		return try await database.writer.read { db in
			try Link.fetchOne(db, key: linkID)!
		}
	}
}

public struct ThumbnailCacheService: @unchecked Sendable {
	private let cacheDirectory: URL
	private let fileManager: FileManager
	private let downloader: @Sendable (URL) async throws -> Data

	public init(
		cacheDirectory: URL,
		fileManager: FileManager = .default,
		downloader: @escaping @Sendable (URL) async throws -> Data
	) {
		self.cacheDirectory = cacheDirectory
		self.fileManager = fileManager
		self.downloader = downloader
	}

	public init(cacheDirectory: URL? = nil, fileManager: FileManager = .default) throws {
		let directory: URL
		if let cacheDirectory {
			directory = cacheDirectory
		} else {
			directory = try FractalLensDatabase
				.appSupportDirectory(fileManager: fileManager)
				.appendingPathComponent("Thumbnails", isDirectory: true)
		}
		self.init(cacheDirectory: directory, fileManager: fileManager) { url in
			let (data, response) = try await URLSession.shared.data(from: url)
			if let http = response as? HTTPURLResponse, !(200..<400).contains(http.statusCode) {
				throw URLError(.badServerResponse)
			}
			return data
		}
	}

	public func localThumbnail(for link: Link) async throws -> URL? {
		guard let thumbnail = link.thumbnail,
			  let remoteURL = URL(string: thumbnail),
			  remoteURL.scheme == "http" || remoteURL.scheme == "https" else {
			return nil
		}
		try fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
		let destination = cacheDirectory.appendingPathComponent(cacheFilename(for: remoteURL))
		if fileManager.fileExists(atPath: destination.path) {
			return destination
		}
		let data = try await downloader(remoteURL)
		try data.write(to: destination, options: [.atomic])
		return destination
	}

	private func cacheFilename(for url: URL) -> String {
		let encoded = Data(url.absoluteString.utf8)
			.base64EncodedString()
			.replacingOccurrences(of: "/", with: "_")
			.replacingOccurrences(of: "+", with: "-")
			.replacingOccurrences(of: "=", with: "")
		let ext = url.pathExtension.isEmpty ? "img" : url.pathExtension
		return "\(encoded).\(ext)"
	}
}
