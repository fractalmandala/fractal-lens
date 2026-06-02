import FractalLensCore
import GRDB
import XCTest

final class ArchiveTests: XCTestCase {
	func testExportArchiveWritesPackageFilesAndExcludesTombstones() async throws {
		let fileManager = FileManager.default
		let root = fileManager.temporaryDirectory.appendingPathComponent("FractalLensArchiveTests-\(UUID().uuidString)", isDirectory: true)
		try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
		defer { try? fileManager.removeItem(at: root) }

		let database = try FractalLensDatabase(inMemory: true)
		let thumbnailDirectory = root.appendingPathComponent("source-thumbnails", isDirectory: true)
		try fileManager.createDirectory(at: thumbnailDirectory, withIntermediateDirectories: true)
		try Data("thumbnail".utf8).write(to: thumbnailDirectory.appendingPathComponent("twitter.png"))
		let suiteName = "FractalLensArchiveTests-\(UUID().uuidString)"
		let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
		defer { defaults.removePersistentDomain(forName: suiteName) }
		let settingsStore = AppSettingsStore(userDefaults: defaults)
		try settingsStore.save(FractalLensAppSettings(selectedThemeID: "theme-dark", selectedThemeMode: .dark))

		try await database.writer.write { db in
			try Link(id: "link-1", originalUrl: "https://x.com/a", normalizedUrl: "https://x.com/a", title: "X").insert(db)
			try DeletedURL(normalizedUrl: "https://deleted.example").insert(db)
			try FractalTheme(id: "theme-dark", name: "Dark", type: ThemeMode.dark.rawValue, tokens: "{}").insert(db)
		}

		let archiveURL = root.appendingPathComponent("backup.fractallensarchive", isDirectory: true)
		_ = try await ArchiveService(
			database: database,
			settingsStore: settingsStore,
			thumbnailDirectory: thumbnailDirectory,
			fileManager: fileManager
		).exportArchive(to: archiveURL)

		XCTAssertTrue(fileManager.fileExists(atPath: archiveURL.appendingPathComponent("manifest.json").path))
		XCTAssertTrue(fileManager.fileExists(atPath: archiveURL.appendingPathComponent("database.sqlite").path))
		XCTAssertTrue(fileManager.fileExists(atPath: archiveURL.appendingPathComponent("settings.json").path))
		XCTAssertTrue(fileManager.fileExists(atPath: archiveURL.appendingPathComponent("themes.json").path))
		XCTAssertTrue(fileManager.fileExists(atPath: archiveURL.appendingPathComponent("thumbnails/twitter.png").path))
		let manifestDecoder = JSONDecoder()
		manifestDecoder.dateDecodingStrategy = .iso8601
		let manifest = try manifestDecoder.decode(
			FractalLensArchiveManifest.self,
			from: Data(contentsOf: archiveURL.appendingPathComponent("manifest.json"))
		)
		XCTAssertEqual(manifest.format, "fractallensarchive")
		XCTAssertEqual(manifest.version, 1)
		XCTAssertEqual(manifest.appVersion, "1.0-local")

		let archivedDatabase = try FractalLensDatabase(path: archiveURL.appendingPathComponent("database.sqlite").path)
		let archivedCounts = try await archivedDatabase.writer.read { db in
			(try Link.fetchCount(db), try DeletedURL.fetchCount(db), try FractalTheme.fetchCount(db))
		}
		XCTAssertEqual(archivedCounts.0, 1)
		XCTAssertEqual(archivedCounts.1, 0)
		XCTAssertEqual(archivedCounts.2, 3)
	}

	func testMergeRestoreAppliesArchiveRowsSettingsAndThumbnails() async throws {
		let fileManager = FileManager.default
		let root = fileManager.temporaryDirectory.appendingPathComponent("FractalLensArchiveRestoreTests-\(UUID().uuidString)", isDirectory: true)
		try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
		defer { try? fileManager.removeItem(at: root) }

		let sourceDatabase = try FractalLensDatabase(inMemory: true)
		let sourceThumbnails = root.appendingPathComponent("source-thumbnails", isDirectory: true)
		try fileManager.createDirectory(at: sourceThumbnails, withIntermediateDirectories: true)
		try Data("restored".utf8).write(to: sourceThumbnails.appendingPathComponent("restored.png"))
		let sourceSuiteName = "FractalLensArchiveSource-\(UUID().uuidString)"
		let sourceDefaults = try XCTUnwrap(UserDefaults(suiteName: sourceSuiteName))
		defer { sourceDefaults.removePersistentDomain(forName: sourceSuiteName) }
		let sourceSettings = AppSettingsStore(userDefaults: sourceDefaults)
		try sourceSettings.save(FractalLensAppSettings(selectedThemeID: "archive-theme", selectedThemeMode: .light))
		try await sourceDatabase.writer.write { db in
			try Link(id: "archive-link", originalUrl: "https://archive.example", normalizedUrl: "https://archive.example", title: "Archive").insert(db)
			try FractalGroup(id: "archive-group", name: "Archive Group", color: "#ffffff").insert(db)
			try FractalTheme(id: "archive-theme", name: "Archive Light", type: ThemeMode.light.rawValue, tokens: "{}").insert(db)
		}

		let archiveURL = root.appendingPathComponent("restore.fractallensarchive", isDirectory: true)
		_ = try await ArchiveService(
			database: sourceDatabase,
			settingsStore: sourceSettings,
			thumbnailDirectory: sourceThumbnails,
			fileManager: fileManager
		).exportArchive(to: archiveURL)

		let targetDatabase = try FractalLensDatabase(inMemory: true)
		let targetThumbnails = root.appendingPathComponent("target-thumbnails", isDirectory: true)
		let targetSuiteName = "FractalLensArchiveTarget-\(UUID().uuidString)"
		let targetDefaults = try XCTUnwrap(UserDefaults(suiteName: targetSuiteName))
		defer { targetDefaults.removePersistentDomain(forName: targetSuiteName) }
		let targetSettings = AppSettingsStore(userDefaults: targetDefaults)
		try await targetDatabase.writer.write { db in
			try Link(id: "current-link", originalUrl: "https://current.example", normalizedUrl: "https://current.example", title: "Current").insert(db)
		}

		try await ArchiveService(
			database: targetDatabase,
			settingsStore: targetSettings,
			thumbnailDirectory: targetThumbnails,
			fileManager: fileManager
		).restoreArchive(from: archiveURL, mode: .merge)

		let state = try await targetDatabase.writer.read { db in
			(
				try Link.fetchOne(db, key: "current-link") != nil,
				try Link.fetchOne(db, key: "archive-link") != nil,
				try FractalGroup.fetchOne(db, key: "archive-group") != nil,
				try FractalTheme.fetchOne(db, key: "archive-theme") != nil
			)
		}
		XCTAssertTrue(state.0)
		XCTAssertTrue(state.1)
		XCTAssertTrue(state.2)
		XCTAssertTrue(state.3)
		XCTAssertEqual(targetSettings.load().selectedThemeID, "archive-theme")
		XCTAssertTrue(fileManager.fileExists(atPath: targetThumbnails.appendingPathComponent("restored.png").path))
	}
}
