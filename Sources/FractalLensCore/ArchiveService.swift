import Foundation
import GRDB

public enum ArchiveRestoreMode: String, Codable, Sendable {
	case replace
	case merge
}

public struct FractalLensArchiveManifest: Codable, Equatable, Sendable {
	public var format: String
	public var version: Int
	public var appVersion: String
	public var databaseSchemaVersion: Int
	public var exportedAt: Date

	public init(
		format: String = "fractallensarchive",
		version: Int = 1,
		appVersion: String = "1.0-local",
		databaseSchemaVersion: Int = 1,
		exportedAt: Date = Date()
	) {
		self.format = format
		self.version = version
		self.appVersion = appVersion
		self.databaseSchemaVersion = databaseSchemaVersion
		self.exportedAt = exportedAt
	}
}

public struct ArchiveService: ArchiveServicing, @unchecked Sendable {
	private let database: FractalLensDatabase
	private let settingsStore: AppSettingsStore
	private let thumbnailDirectory: URL
	private let fileManager: FileManager
	private let encoder: JSONEncoder
	private let decoder: JSONDecoder

	public init(
		database: FractalLensDatabase,
		settingsStore: AppSettingsStore = AppSettingsStore(),
		thumbnailDirectory: URL? = nil,
		fileManager: FileManager = .default
	) throws {
		self.database = database
		self.settingsStore = settingsStore
		self.fileManager = fileManager
		if let thumbnailDirectory {
			self.thumbnailDirectory = thumbnailDirectory
		} else {
			self.thumbnailDirectory = try FractalLensDatabase
				.appSupportDirectory(fileManager: fileManager)
				.appendingPathComponent("Thumbnails", isDirectory: true)
		}
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
		encoder.dateEncodingStrategy = .iso8601
		self.encoder = encoder
		let decoder = JSONDecoder()
		decoder.dateDecodingStrategy = .iso8601
		self.decoder = decoder
	}

	public func exportArchive(to archiveURL: URL) async throws -> URL {
		if fileManager.fileExists(atPath: archiveURL.path) {
			try fileManager.removeItem(at: archiveURL)
		}
		try fileManager.createDirectory(at: archiveURL, withIntermediateDirectories: true)

		let schemaVersion = try await database.writer.read { db in
			try Int.fetchOne(db, sql: "PRAGMA user_version") ?? 0
		}
		try encoder.encode(FractalLensArchiveManifest(databaseSchemaVersion: schemaVersion))
			.write(to: archiveURL.appendingPathComponent("manifest.json"), options: [.atomic])
		try settingsStore.exportData()
			.write(to: archiveURL.appendingPathComponent("settings.json"), options: [.atomic])

		let themes = try await database.writer.read { db in
			try FractalTheme.order(Column("name")).fetchAll(db)
		}
		try encoder.encode(themes)
			.write(to: archiveURL.appendingPathComponent("themes.json"), options: [.atomic])

		let databaseURL = archiveURL.appendingPathComponent("database.sqlite")
		try await writeDatabaseSnapshot(to: databaseURL)
		try await removeTombstones(from: databaseURL)
		try copyThumbnails(to: archiveURL.appendingPathComponent("thumbnails", isDirectory: true))
		return archiveURL
	}

	public func restoreArchive(from archiveURL: URL, mode: ArchiveRestoreMode) async throws {
		let databaseURL = archiveURL.appendingPathComponent("database.sqlite")
		guard fileManager.fileExists(atPath: databaseURL.path) else {
			throw ArchiveError.missingDatabase
		}
		let settingsURL = archiveURL.appendingPathComponent("settings.json")
		if fileManager.fileExists(atPath: settingsURL.path) {
			let settings = try decoder.decode(FractalLensAppSettings.self, from: Data(contentsOf: settingsURL))
			try settingsStore.save(settings)
		}
		try await database.writer.write { db in
			try db.execute(sql: "ATTACH DATABASE ? AS archive", arguments: [databaseURL.path])
			defer {
				try? db.execute(sql: "DETACH DATABASE archive")
			}
			switch mode {
			case .replace:
				try replaceCurrentDatabase(fromArchive: db)
			case .merge:
				try mergeArchive(into: db)
			}
		}
		try restoreThumbnails(from: archiveURL.appendingPathComponent("thumbnails", isDirectory: true))
	}

	private func writeDatabaseSnapshot(to destination: URL) async throws {
		if fileManager.fileExists(atPath: destination.path) {
			try fileManager.removeItem(at: destination)
		}
		let destinationQueue = try DatabaseQueue(path: destination.path)
		try database.writer.backup(to: destinationQueue)
	}

	private func removeTombstones(from databaseURL: URL) async throws {
		let snapshot = try DatabaseQueue(path: databaseURL.path)
		try await snapshot.write { db in
			try db.execute(sql: "DELETE FROM deleted_urls")
		}
	}

	private func copyThumbnails(to destination: URL) throws {
		if fileManager.fileExists(atPath: destination.path) {
			try fileManager.removeItem(at: destination)
		}
		try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
		guard fileManager.fileExists(atPath: thumbnailDirectory.path) else { return }
		for item in try fileManager.contentsOfDirectory(at: thumbnailDirectory, includingPropertiesForKeys: nil) {
			try fileManager.copyItem(at: item, to: destination.appendingPathComponent(item.lastPathComponent))
		}
	}

	private func restoreThumbnails(from source: URL) throws {
		guard fileManager.fileExists(atPath: source.path) else { return }
		try fileManager.createDirectory(at: thumbnailDirectory, withIntermediateDirectories: true)
		for item in try fileManager.contentsOfDirectory(at: source, includingPropertiesForKeys: nil) {
			let destination = thumbnailDirectory.appendingPathComponent(item.lastPathComponent)
			if fileManager.fileExists(atPath: destination.path) {
				try fileManager.removeItem(at: destination)
			}
			try fileManager.copyItem(at: item, to: destination)
		}
	}

	private func replaceCurrentDatabase(fromArchive db: Database) throws {
		for table in ["sync_runs", "themes", "deleted_urls", "link_groups", "link_visits", "browser_sources", "links", "groups"] {
			try db.execute(sql: "DELETE FROM \(table)")
		}
		for table in ["groups", "links", "browser_sources", "link_visits", "link_groups", "themes", "sync_runs"] {
			try db.execute(sql: "INSERT INTO \(table) SELECT * FROM archive.\(table)")
		}
	}

	private func mergeArchive(into db: Database) throws {
		try mergeGroups(into: db)
		try mergeLinks(into: db)
		for table in ["browser_sources", "link_visits", "link_groups", "themes", "sync_runs"] {
			try db.execute(sql: "INSERT OR REPLACE INTO \(table) SELECT * FROM archive.\(table)")
		}
	}

	private func mergeGroups(into db: Database) throws {
		try db.execute(sql: "INSERT OR REPLACE INTO groups SELECT * FROM archive.groups")
	}

	private func mergeLinks(into db: Database) throws {
		try db.execute(sql: "INSERT OR REPLACE INTO links SELECT * FROM archive.links")
	}
}

public enum ArchiveError: Error, Equatable {
	case missingDatabase
}
