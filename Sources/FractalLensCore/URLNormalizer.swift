import Foundation

public enum URLNormalizationError: Error, Equatable {
	case invalidURL(String)
}

public struct URLNormalizer: URLNormalizing, Sendable {
	private let trackingParameterNames: Set<String>

	public init(trackingParameterNames: Set<String> = ["fbclid", "gclid"]) {
		self.trackingParameterNames = trackingParameterNames
	}

	public func normalize(originalURL: String) throws -> String {
		let trimmed = originalURL.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else {
			throw URLNormalizationError.invalidURL(originalURL)
		}

		let withScheme = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
		guard var components = URLComponents(string: withScheme),
		      let host = components.host?.lowercased(),
		      !host.isEmpty
		else {
			throw URLNormalizationError.invalidURL(originalURL)
		}

		components.scheme = "https"
		components.host = host
		components.fragment = nil

		let normalizedQueryItems = (components.queryItems ?? [])
			.filter { item in
				let lower = item.name.lowercased()
				return !lower.hasPrefix("utm_") && !trackingParameterNames.contains(lower)
			}
			.sorted { lhs, rhs in
				if lhs.name == rhs.name {
					return (lhs.value ?? "") < (rhs.value ?? "")
				}
				return lhs.name < rhs.name
			}
		components.queryItems = normalizedQueryItems.isEmpty ? nil : normalizedQueryItems

		if let youtube = normalizeYouTube(components: components, host: host) {
			return youtube
		}
		if let drive = normalizeGoogleDrive(components: components, host: host) {
			return drive
		}

		components.path = normalizedPath(components.path)
		components.percentEncodedHost = components.percentEncodedHost?.lowercased()

		guard let url = components.url else {
			throw URLNormalizationError.invalidURL(originalURL)
		}
		return url.absoluteString
	}

	private func normalizedPath(_ path: String) -> String {
		guard path.count > 1 else { return "" }
		return path.hasSuffix("/") ? String(path.dropLast()) : path
	}

	private func normalizeYouTube(components: URLComponents, host: String) -> String? {
		let path = normalizedPath(components.path)
		let videoID: String?
		let playlistID: String?

		if host == "youtu.be" {
			videoID = path.split(separator: "/").first.map(String.init)
			playlistID = components.queryItems?.first { $0.name == "list" }?.value
		} else if host == "youtube.com" || host.hasSuffix(".youtube.com") {
			let parts = path.split(separator: "/").map(String.init)
			if path == "/watch" || path.isEmpty {
				videoID = components.queryItems?.first { $0.name == "v" }?.value
			} else if parts.first == "shorts" || parts.first == "embed" || parts.first == "live" {
				videoID = parts.dropFirst().first
			} else {
				videoID = nil
			}
			playlistID = components.queryItems?.first { $0.name == "list" }?.value
		} else {
			return nil
		}

		if let videoID, !videoID.isEmpty {
			var result = "https://www.youtube.com/watch?v=\(videoID)"
			if let playlistID, !playlistID.isEmpty {
				result += "&list=\(playlistID)"
			}
			return result
		}

		if let playlistID, !playlistID.isEmpty {
			return "https://www.youtube.com/playlist?list=\(playlistID)"
		}

		return nil
	}

	private func normalizeGoogleDrive(components: URLComponents, host: String) -> String? {
		if host == "accounts.google.com" || host.hasSuffix(".accounts.google.com") || host == "drive.google.com" {
			for name in ["continue", "followup"] {
				guard let value = components.queryItems?.first(where: { $0.name == name })?.value,
				      let nested = URLComponents(string: value),
				      let nestedHost = nested.host?.lowercased(),
				      let normalized = normalizeGoogleDrive(components: nested, host: nestedHost) else {
					continue
				}
				return normalized
			}
		}

		guard host == "drive.google.com" || host.hasSuffix(".drive.google.com") else {
			return nil
		}
		let parts = normalizedPath(components.path).split(separator: "/").map(String.init)
		guard let fileID = googleDriveFileID(from: parts), !fileID.isEmpty else {
			return nil
		}
		return "https://drive.google.com/file/d/\(fileID)"
	}

	private func googleDriveFileID(from pathParts: [String]) -> String? {
		for index in pathParts.indices where pathParts[index] == "d" {
			let next = pathParts.index(after: index)
			if next < pathParts.endIndex {
				return pathParts[next]
			}
		}
		return nil
	}
}
