import CoreSpotlight
import FractalLensCore
import GRDB
import UniformTypeIdentifiers

struct SpotlightIndexer {
	func indexAllLinks(database: FractalLensDatabase) async throws {
		let links = try await database.writer.read { db in
			try Link.fetchAll(db)
		}
		let items = links.map { item(for: SpotlightDocument(link: $0)) }
		try await CSSearchableIndex.default().indexSearchableItems(items)
	}

	func delete(linkID: String) async throws {
		try await CSSearchableIndex.default().deleteSearchableItems(withIdentifiers: ["fractallens-link-\(linkID)"])
	}

	private func item(for document: SpotlightDocument) -> CSSearchableItem {
		let attributes = CSSearchableItemAttributeSet(contentType: .url)
		attributes.title = document.title
		attributes.contentDescription = document.contentDescription
		attributes.keywords = document.keywords
		attributes.url = document.url
		return CSSearchableItem(
			uniqueIdentifier: document.uniqueIdentifier,
			domainIdentifier: "in.fractalmandala.fractallens.links",
			attributeSet: attributes
		)
	}
}
