import FractalLensCore
import XCTest

final class SpotlightTests: XCTestCase {
	func testBuildsSearchableDocumentsFromLinks() {
		let link = Link(
			id: "link-1",
			originalUrl: "https://example.com/path",
			normalizedUrl: "https://example.com/path",
			title: "Example Title",
			description: "Example description"
		)

		let document = SpotlightDocument(link: link)

		XCTAssertEqual(document.uniqueIdentifier, "fractallens-link-link-1")
		XCTAssertEqual(document.title, "Example Title")
		XCTAssertEqual(document.contentDescription, "Example description")
		XCTAssertEqual(document.url, URL(string: "https://example.com/path"))
		XCTAssertEqual(document.keywords, ["Example Title", "https://example.com/path"])
	}
}
