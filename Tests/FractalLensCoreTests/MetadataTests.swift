import FractalLensCore
import GRDB
import XCTest

final class MetadataTests: XCTestCase {
	func testExtractsPageMetadataAndFaviconFallbackFromHTML() throws {
		let html = """
		<html>
		<head>
			<title>HTML Title</title>
			<meta property="og:title" content="Open Graph Title">
			<meta name="description" content="Plain description">
			<meta property="og:image" content="/images/card.png">
		</head>
		<body></body>
		</html>
		"""

		let metadata = try PageMetadataParser().parse(html: html, pageURL: URL(string: "https://example.com/docs/page")!)

		XCTAssertEqual(metadata.title, "Open Graph Title")
		XCTAssertEqual(metadata.description, "Plain description")
		XCTAssertEqual(metadata.thumbnail, "https://example.com/images/card.png")
	}

	func testUsesFaviconFallbackWhenNoMetadataImageExists() throws {
		let html = """
		<html>
		<head>
			<title>Only Title</title>
			<meta name="twitter:description" content="Twitter description">
		</head>
		<body></body>
		</html>
		"""

		let metadata = try PageMetadataParser().parse(html: html, pageURL: URL(string: "https://example.com/a/b")!)

		XCTAssertEqual(metadata.title, "Only Title")
		XCTAssertEqual(metadata.description, "Twitter description")
		XCTAssertEqual(metadata.thumbnail, "https://example.com/favicon.ico")
	}

	func testAppliesFetchedMetadataWithoutOverwritingUserEditedFields() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		try await database.writer.write { db in
			try Link(
				id: "link-1",
				originalUrl: "https://example.com",
				normalizedUrl: "https://example.com",
				title: "Manual title",
				description: "Imported description",
				thumbnail: "old-thumb",
				titleUserEdited: true,
				descriptionUserEdited: false,
				thumbnailUserEdited: false
			).insert(db)
		}

		try await LinkMetadataService(database: database).apply(
			PageMetadata(title: "Fetched title", description: "Fetched description", thumbnail: "new-thumb"),
			toLinkID: "link-1"
		)

		let link = try await database.writer.read { db in
			try Link.fetchOne(db, key: "link-1")
		}

		XCTAssertEqual(link?.title, "Manual title")
		XCTAssertEqual(link?.description, "Fetched description")
		XCTAssertEqual(link?.thumbnail, "new-thumb")
	}

	func testAppliesYouTubeThumbnailWhenMetadataHasNoThumbnail() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		try await database.writer.write { db in
			try Link(
				id: "youtube-link",
				originalUrl: "https://youtu.be/abc123",
				normalizedUrl: "https://www.youtube.com/watch?v=abc123",
				title: "Video"
			).insert(db)
		}

		try await LinkMetadataService(database: database).apply(
			PageMetadata(title: "Fetched title", description: nil, thumbnail: nil),
			toLinkID: "youtube-link"
		)

		let link = try await database.writer.read { db in
			try Link.fetchOne(db, key: "youtube-link")
		}

		XCTAssertEqual(link?.thumbnail, "https://img.youtube.com/vi/abc123/hqdefault.jpg")
	}

	func testManualAddFetchesMetadataAndClearsDeletedURLTombstone() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		try await database.writer.write { db in
			try DeletedURL(normalizedUrl: "https://example.com", originalUrl: "https://example.com").insert(db)
		}

		let service = LinkLibraryService(
			database: database,
			metadataFetcher: StaticMetadataFetcher(
				metadata: PageMetadata(title: "Fetched", description: "Fetched description", thumbnail: "thumb")
			)
		)

		let link = try await service.addManualLink(originalURL: "https://example.com?utm_source=x")

		XCTAssertEqual(link.normalizedUrl, "https://example.com")
		XCTAssertTrue(link.manuallyAdded)
		XCTAssertEqual(link.title, "Fetched")
		XCTAssertEqual(link.description, "Fetched description")
		XCTAssertEqual(link.thumbnail, "thumb")

		let tombstone = try await database.writer.read { db in
			try DeletedURL.fetchOne(db, key: "https://example.com")
		}
		XCTAssertNil(tombstone)
	}

	func testThumbnailCacheLazilyDownloadsAndReusesLocalFile() async throws {
		let cacheDirectory = FileManager.default.temporaryDirectory
			.appendingPathComponent("FractalLensThumbnailTests-\(UUID().uuidString)", isDirectory: true)
		defer { try? FileManager.default.removeItem(at: cacheDirectory) }
		let downloadCounter = DownloadCounter()
		let cache = ThumbnailCacheService(cacheDirectory: cacheDirectory) { url in
			await downloadCounter.increment()
			return Data("image:\(url.absoluteString)".utf8)
		}
		let link = Link(
			id: "link-1",
			originalUrl: "https://example.com",
			normalizedUrl: "https://example.com",
			thumbnail: "https://example.com/card.png"
		)

		let first = try await cache.localThumbnail(for: link)
		let second = try await cache.localThumbnail(for: link)
		let downloadCount = await downloadCounter.value

		XCTAssertEqual(first, second)
		XCTAssertEqual(downloadCount, 1)
		XCTAssertEqual(try Data(contentsOf: XCTUnwrap(first)), Data("image:https://example.com/card.png".utf8))
	}
}

private actor DownloadCounter {
	private var count = 0

	var value: Int { count }

	func increment() {
		count += 1
	}
}

private struct StaticMetadataFetcher: MetadataFetching {
	var metadata: PageMetadata

	func fetchMetadata(for url: URL) async throws -> PageMetadata {
		metadata
	}
}
