import FractalLensCore
import XCTest

final class URLNormalizerTests: XCTestCase {
	func testNormalizesCoreURLIdentityRules() throws {
		let normalizer = URLNormalizer()

		XCTAssertEqual(
			try normalizer.normalize(originalURL: "http://Example.com/path/?b=2&utm_source=x&a=1#section"),
			"https://example.com/path?a=1&b=2"
		)
		XCTAssertEqual(
			try normalizer.normalize(originalURL: "https://example.com/path/"),
			"https://example.com/path"
		)
		XCTAssertEqual(
			try normalizer.normalize(originalURL: "example.com"),
			"https://example.com"
		)
	}

	func testNormalizesYouTubeVariants() throws {
		let normalizer = URLNormalizer()

		let canonical = "https://www.youtube.com/watch?v=abc123"
		XCTAssertEqual(try normalizer.normalize(originalURL: "https://youtu.be/abc123?utm_medium=x"), canonical)
		XCTAssertEqual(try normalizer.normalize(originalURL: "https://youtube.com/shorts/abc123?fbclid=1"), canonical)
		XCTAssertEqual(try normalizer.normalize(originalURL: "https://www.youtube.com/embed/abc123"), canonical)
		XCTAssertEqual(
			try normalizer.normalize(originalURL: "https://www.youtube.com/watch?v=abc123&list=PL1&utm_source=x"),
			"https://www.youtube.com/watch?v=abc123&list=PL1"
		)
	}

	func testNormalizesGoogleDriveFileVariantsAndAuthRedirectsByFileID() throws {
		let normalizer = URLNormalizer()
		let expected = "https://drive.google.com/file/d/16SGxWQj_8PPBpyWaP6eWvsSQ3Wh45c_Q"
		let urls = [
			"https://drive.google.com/file/d/16SGxWQj_8PPBpyWaP6eWvsSQ3Wh45c_Q/view?pli=1",
			"https://drive.google.com/file/u/0/d/16SGxWQj_8PPBpyWaP6eWvsSQ3Wh45c_Q/view?usp=sharing&pli=1",
			"https://accounts.google.com/ServiceLogin?service=wise&passive=1209600&osid=1&continue=https://drive.google.com/file/d/16SGxWQj_8PPBpyWaP6eWvsSQ3Wh45c_Q/view?usp%3Dsharing&followup=https://drive.google.com/file/d/16SGxWQj_8PPBpyWaP6eWvsSQ3Wh45c_Q/view?usp%3Dsharing&authuser=0",
			"https://drive.google.com/accounts/SetOSID?authuser=0&continue=https://drive.google.com/file/d/16SGxWQj_8PPBpyWaP6eWvsSQ3Wh45c_Q/view?usp%3Dsharing%26pli%3D1%26authuser%3D0&osidt=token"
		]

		for url in urls {
			XCTAssertEqual(try normalizer.normalize(originalURL: url), expected)
		}
	}

	func testRejectsInvalidURL() {
		XCTAssertThrowsError(try URLNormalizer().normalize(originalURL: " "))
	}
}
