import Foundation
import GRDB
import HTMLToMarkdown
import SwiftSoup
import Yams

public enum MarkdownExportError: Error, Equatable {
	case missingLink(String)
	case invalidURL(String)
}

public struct MarkdownExporter: MarkdownExporting, @unchecked Sendable {
	private let database: FractalLensDatabase
	private let outputDirectory: URL
	private let fileManager: FileManager
	private let fetchHTML: @Sendable (URL) async throws -> String
	private let fetchData: @Sendable (URL) async throws -> Data

	public init(
		database: FractalLensDatabase,
		outputDirectory: URL,
		fileManager: FileManager = .default,
		fetchHTML: @escaping @Sendable (URL) async throws -> String = MarkdownExporter.liveFetchHTML,
		fetchData: @escaping @Sendable (URL) async throws -> Data = MarkdownExporter.liveFetchData
	) {
		self.database = database
		self.outputDirectory = outputDirectory
		self.fileManager = fileManager
		self.fetchHTML = fetchHTML
		self.fetchData = fetchData
	}

	public func export(_ request: MarkdownExportRequest) async throws -> MarkdownExportResult {
		try fileManager.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
		let links = try await database.writer.read { db in
			try request.linkIDs.map { linkID -> Link in
				guard let link = try Link.fetchOne(db, key: linkID) else {
					throw MarkdownExportError.missingLink(linkID)
				}
				return link
			}
		}

		var exported: [URL] = []
		var usedFilenames: Set<String> = []
		for link in links {
			try Task.checkCancellation()
			let filename = uniqueFilename(for: link, usedFilenames: &usedFilenames)
			let destination = outputDirectory.appendingPathComponent(filename)
			let markdown = await markdownDocument(for: link, downloadImages: request.downloadImages)
			try markdown.write(to: destination, atomically: true, encoding: .utf8)
			exported.append(destination)
		}
		return MarkdownExportResult(exportedFileURLs: exported)
	}

	private func markdownDocument(for link: Link, downloadImages: Bool) async -> String {
		let frontmatter = yamlFrontmatter(for: link)
		guard let url = URL(string: link.originalUrl) else {
			return frontmatter + failureNote("Invalid URL: \(link.originalUrl)")
		}

		do {
			let html = try await fetchHTML(url)
			let bodyHTML = try await extractedContentHTML(from: html, pageURL: url, downloadImages: downloadImages)
			let markdown = try HTMLToMarkdown.convert(
				bodyHTML,
				plugins: [
					BasePlugin(),
					CommonmarkPlugin(),
					GFMPlugin(),
					TypographyPlugin(),
					YouTubeEmbedPlugin()
				]
			)
			let trimmed = markdown.trimmingCharacters(in: .whitespacesAndNewlines)
			return frontmatter + (trimmed.isEmpty ? failureNote("No readable page content was found.") : trimmed + "\n")
		} catch {
			return frontmatter + failureNote("The page content could not be fetched or converted. \(error)")
		}
	}

	private func extractedContentHTML(from html: String, pageURL: URL, downloadImages: Bool) async throws -> String {
		let document = try SwiftSoup.parse(html, pageURL.absoluteString)
		try document.select("script, style, nav, footer").remove()
		let selected = try document.select("article").first()
			?? document.select("main").first()
			?? document.body()
			?? document

		if downloadImages {
			try await localizeImages(in: selected, pageURL: pageURL)
		}

		return try selected.outerHtml()
	}

	private func localizeImages(in element: Element, pageURL: URL) async throws {
		let images = try element.select("img[src]").array()
		guard !images.isEmpty else { return }
		let imagesDirectory = outputDirectory.appendingPathComponent("images", isDirectory: true)
		try fileManager.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)

		var usedNames: Set<String> = []
		for image in images {
			try Task.checkCancellation()
			let source = try image.attr("src")
			guard let imageURL = URL(string: source, relativeTo: pageURL)?.absoluteURL,
				  imageURL.scheme == "http" || imageURL.scheme == "https" else {
				continue
			}
			let filename = uniqueImageFilename(for: imageURL, usedNames: &usedNames)
			let destination = imagesDirectory.appendingPathComponent(filename)
			do {
				let data = try await fetchData(imageURL)
				try data.write(to: destination, options: [.atomic])
				try image.attr("src", "images/\(filename)")
			} catch {
				continue
			}
		}
	}

	private func yamlFrontmatter(for link: Link) -> String {
		var object: [String: Any] = [
			"title": link.title.isEmpty ? link.normalizedUrl : link.title,
			"url": link.originalUrl,
			"normalizedUrl": link.normalizedUrl
		]
		if let description = link.description, !description.isEmpty {
			object["description"] = description
		}
		if let thumbnail = link.thumbnail, !thumbnail.isEmpty {
			object["thumbnail"] = thumbnail
		}
		if let lastVisitedAt = link.lastVisitedAt {
			object["lastVisitedAt"] = ISO8601DateFormatter().string(from: lastVisitedAt)
		}
		object["visitCount"] = link.visitCount
		object["starred"] = link.isStarred

		let yaml = (try? Yams.dump(object: object, sortKeys: true)) ?? ""
		return "---\n\(yaml)---\n\n"
	}

	private func failureNote(_ message: String) -> String {
		"""
		> Export note: \(message)

		"""
	}

	private func uniqueFilename(for link: Link, usedFilenames: inout Set<String>) -> String {
		let base = slug(link.title.isEmpty ? link.normalizedUrl : link.title)
		var candidate = "\(base).md"
		var counter = 2
		while usedFilenames.contains(candidate) || fileManager.fileExists(atPath: outputDirectory.appendingPathComponent(candidate).path) {
			candidate = "\(base)-\(counter).md"
			counter += 1
		}
		usedFilenames.insert(candidate)
		return candidate
	}

	private func uniqueImageFilename(for url: URL, usedNames: inout Set<String>) -> String {
		let rawBase = url.deletingPathExtension().lastPathComponent
		let base = slug(rawBase.isEmpty ? url.host ?? "image" : rawBase)
		let ext = url.pathExtension.isEmpty ? "img" : url.pathExtension.lowercased()
		var candidate = "\(base).\(ext)"
		var counter = 2
		while usedNames.contains(candidate) || fileManager.fileExists(atPath: outputDirectory.appendingPathComponent("images/\(candidate)").path) {
			candidate = "\(base)-\(counter).\(ext)"
			counter += 1
		}
		usedNames.insert(candidate)
		return candidate
	}

	private func slug(_ value: String) -> String {
		let lower = value.lowercased()
		var result = ""
		var previousWasSeparator = false
		for scalar in lower.unicodeScalars {
			if CharacterSet.alphanumerics.contains(scalar) {
				result.unicodeScalars.append(scalar)
				previousWasSeparator = false
			} else if !previousWasSeparator {
				result.append("-")
				previousWasSeparator = true
			}
		}
		let trimmed = result.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
		return trimmed.isEmpty ? "untitled" : trimmed
	}

	public static func liveFetchHTML(url: URL) async throws -> String {
		var request = URLRequest(url: url, timeoutInterval: 15)
		request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
		request.setValue("FractalLens/1.0", forHTTPHeaderField: "User-Agent")
		let (data, response) = try await URLSession.shared.data(for: request)
		if let http = response as? HTTPURLResponse, !(200..<400).contains(http.statusCode) {
			throw URLError(.badServerResponse)
		}
		guard let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
			throw URLError(.cannotDecodeContentData)
		}
		return html
	}

	public static func liveFetchData(url: URL) async throws -> Data {
		var request = URLRequest(url: url, timeoutInterval: 15)
		request.setValue("FractalLens/1.0", forHTTPHeaderField: "User-Agent")
		let (data, response) = try await URLSession.shared.data(for: request)
		if let http = response as? HTTPURLResponse, !(200..<400).contains(http.statusCode) {
			throw URLError(.badServerResponse)
		}
		return data
	}
}
