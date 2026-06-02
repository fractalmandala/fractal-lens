import FractalLensCore
import GRDB
import XCTest

final class MarkdownExportTests: XCTestCase {
	func testExportsArticleContentWithYamlFrontmatterAndSlugFilename() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		let outputDirectory = FileManager.default.temporaryDirectory
			.appendingPathComponent("FractalLensMarkdownExport-\(UUID().uuidString)", isDirectory: true)
		defer { try? FileManager.default.removeItem(at: outputDirectory) }

		try await database.writer.write { db in
			try Link(
				id: "link-1",
				originalUrl: "https://example.com/articles/one",
				normalizedUrl: "https://example.com/articles/one",
				title: "A Test Article!",
				description: "Short summary",
				thumbnail: "https://example.com/cover.jpg"
			).insert(db)
		}

		let exporter = MarkdownExporter(
			database: database,
			outputDirectory: outputDirectory,
			fetchHTML: { url in
				XCTAssertEqual(url.absoluteString, "https://example.com/articles/one")
				return """
				<html>
					<body>
						<nav>Navigation should not export</nav>
						<article>
							<h1>Article Heading</h1>
							<p>Article body with <strong>bold text</strong>.</p>
						</article>
						<footer>Footer should not export</footer>
					</body>
				</html>
				"""
			}
		)

		let result = try await exporter.export(MarkdownExportRequest(linkIDs: ["link-1"]))

		XCTAssertEqual(result.exportedFileURLs.map(\.lastPathComponent), ["a-test-article.md"])
		let markdown = try String(contentsOf: result.exportedFileURLs[0], encoding: .utf8)
		XCTAssertTrue(markdown.hasPrefix("---\n"))
		XCTAssertTrue(markdown.contains("title: A Test Article!"))
		XCTAssertTrue(markdown.contains("url: https://example.com/articles/one"))
		XCTAssertTrue(markdown.contains("description: Short summary"))
		XCTAssertTrue(markdown.contains("thumbnail: https://example.com/cover.jpg"))
		XCTAssertTrue(markdown.contains("# Article Heading"))
		XCTAssertTrue(markdown.contains("**bold text**"))
		XCTAssertFalse(markdown.contains("Navigation should not export"))
		XCTAssertFalse(markdown.contains("Footer should not export"))
	}

	func testExportWritesFailureNoteWhenFetchFails() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		let outputDirectory = FileManager.default.temporaryDirectory
			.appendingPathComponent("FractalLensMarkdownExport-\(UUID().uuidString)", isDirectory: true)
		defer { try? FileManager.default.removeItem(at: outputDirectory) }

		try await database.writer.write { db in
			try Link(
				id: "link-1",
				originalUrl: "https://example.com/missing",
				normalizedUrl: "https://example.com/missing",
				title: "Missing Page"
			).insert(db)
		}

		let exporter = MarkdownExporter(
			database: database,
			outputDirectory: outputDirectory,
			fetchHTML: { _ in throw URLError(.timedOut) }
		)

		let result = try await exporter.export(MarkdownExportRequest(linkIDs: ["link-1"]))
		let markdown = try String(contentsOf: result.exportedFileURLs[0], encoding: .utf8)

		XCTAssertTrue(markdown.contains("title: Missing Page"))
		XCTAssertTrue(markdown.contains("Export note"))
		XCTAssertTrue(markdown.contains("The page content could not be fetched"))
	}

	func testBulkExportDownloadsImagesWhenRequested() async throws {
		let database = try FractalLensDatabase(inMemory: true)
		let outputDirectory = FileManager.default.temporaryDirectory
			.appendingPathComponent("FractalLensMarkdownExport-\(UUID().uuidString)", isDirectory: true)
		defer { try? FileManager.default.removeItem(at: outputDirectory) }

		try await database.writer.write { db in
			try Link(
				id: "link-1",
				originalUrl: "https://example.com/one",
				normalizedUrl: "https://example.com/one",
				title: "First Link"
			).insert(db)
			try Link(
				id: "link-2",
				originalUrl: "https://example.com/two",
				normalizedUrl: "https://example.com/two",
				title: "Second Link"
			).insert(db)
		}

		let exporter = MarkdownExporter(
			database: database,
			outputDirectory: outputDirectory,
			fetchHTML: { url in
				"""
				<html>
					<main>
						<h1>\(url.lastPathComponent)</h1>
						<img src="/assets/cover.png" alt="Cover">
					</main>
				</html>
				"""
			},
			fetchData: { url in
				XCTAssertEqual(url.absoluteString, "https://example.com/assets/cover.png")
				return Data("image-data".utf8)
			}
		)

		let result = try await exporter.export(MarkdownExportRequest(linkIDs: ["link-1", "link-2"], downloadImages: true))

		XCTAssertEqual(result.exportedFileURLs.map(\.lastPathComponent), ["first-link.md", "second-link.md"])
		let first = try String(contentsOf: result.exportedFileURLs[0], encoding: .utf8)
		let second = try String(contentsOf: result.exportedFileURLs[1], encoding: .utf8)
		XCTAssertTrue(first.contains("(images/cover.png)"))
		XCTAssertTrue(second.contains("(images/cover-2.png)"))
		XCTAssertEqual(
			try String(contentsOf: outputDirectory.appendingPathComponent("images/cover.png"), encoding: .utf8),
			"image-data"
		)
		XCTAssertEqual(
			try String(contentsOf: outputDirectory.appendingPathComponent("images/cover-2.png"), encoding: .utf8),
			"image-data"
		)
	}
}
