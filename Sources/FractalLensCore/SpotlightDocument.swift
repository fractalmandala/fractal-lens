import Foundation

public struct SpotlightDocument: Equatable, Sendable {
	public var uniqueIdentifier: String
	public var title: String
	public var contentDescription: String?
	public var url: URL?
	public var keywords: [String]

	public init(link: Link) {
		uniqueIdentifier = "fractallens-link-\(link.id)"
		title = link.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? link.originalUrl : link.title
		contentDescription = link.description
		url = URL(string: link.originalUrl)
		keywords = [title, link.originalUrl]
	}
}
