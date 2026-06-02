import Foundation
import GRDB

public final class FractalLensDatabase: @unchecked Sendable {
	public let writer: any DatabaseWriter

	public static func live(fileManager: FileManager = .default) throws -> FractalLensDatabase {
		let directory = try appSupportDirectory(fileManager: fileManager)
		return try FractalLensDatabase(path: directory.appendingPathComponent("FractalLens.sqlite").path)
	}

	public static func appSupportDirectory(fileManager: FileManager = .default) throws -> URL {
		let base = try fileManager.url(
			for: .applicationSupportDirectory,
			in: .userDomainMask,
			appropriateFor: nil,
			create: true
		)
		let directory = base.appendingPathComponent("Fractal Lens", isDirectory: true)
		try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
		return directory
	}

	public init(path: String) throws {
		writer = try DatabaseQueue(path: path)
		try migrate()
	}

	public init(inMemory: Bool) throws {
		if inMemory {
			writer = try DatabaseQueue()
		} else {
			let url = FileManager.default.temporaryDirectory
				.appendingPathComponent("FractalLens-\(UUID().uuidString).sqlite")
			writer = try DatabaseQueue(path: url.path)
		}
		try migrate()
	}

	public func migrate() throws {
		var migrator = DatabaseMigrator()
		#if DEBUG
		migrator.eraseDatabaseOnSchemaChange = true
		#endif

		migrator.registerMigration("v1_core_schema") { db in
			try db.create(table: "links") { table in
				table.column("id", .text).primaryKey()
				table.column("originalUrl", .text).notNull()
				table.column("normalizedUrl", .text).notNull().unique(onConflict: .abort)
				table.column("title", .text).notNull().defaults(to: "")
				table.column("description", .text)
				table.column("thumbnail", .text)
				table.column("isStarred", .boolean).notNull().defaults(to: false)
				table.column("firstVisitedAt", .datetime)
				table.column("lastVisitedAt", .datetime)
				table.column("visitCount", .integer).notNull().defaults(to: 0)
				table.column("sourceBrowsers", .text).notNull().defaults(to: "[]")
				table.column("titleUserEdited", .boolean).notNull().defaults(to: false)
				table.column("descriptionUserEdited", .boolean).notNull().defaults(to: false)
				table.column("thumbnailUserEdited", .boolean).notNull().defaults(to: false)
				table.column("groupAssignmentUserEdited", .boolean).notNull().defaults(to: false)
				table.column("manuallyAdded", .boolean).notNull().defaults(to: false)
				table.column("createdAt", .datetime).notNull()
				table.column("updatedAt", .datetime).notNull()
			}

			try db.create(index: "idx_links_lastVisitedAt", on: "links", columns: ["lastVisitedAt"])
			try db.create(index: "idx_links_title", on: "links", columns: ["title"])

			try db.create(table: "groups") { table in
				table.column("id", .text).primaryKey()
				table.column("name", .text).notNull()
				table.column("description", .text)
				table.column("logic", .text)
				table.column("whitelist", .text).notNull().defaults(to: "[]")
				table.column("blacklist", .text).notNull().defaults(to: "[]")
				table.column("color", .text).notNull()
				table.column("preferredBrowser", .text)
				table.column("isBuiltIn", .boolean).notNull().defaults(to: false)
				table.column("isSpecial", .boolean).notNull().defaults(to: false)
				table.column("sortOrder", .integer).notNull().defaults(to: 0)
				table.column("createdAt", .datetime).notNull()
				table.column("updatedAt", .datetime).notNull()
			}

			try db.create(index: "idx_groups_sortOrder", on: "groups", columns: ["sortOrder"])

			try db.create(table: "link_visits") { table in
				table.column("id", .text).primaryKey()
				table.column("linkId", .text)
					.notNull()
					.references("links", onDelete: .cascade)
				table.column("visitedAt", .datetime).notNull()
				table.column("sourceBrowser", .text).notNull()
				table.column("sourceKind", .text).notNull()
				table.column("sourceVisitId", .text)
				table.column("createdAt", .datetime).notNull()
			}

			try db.create(index: "idx_link_visits_link_period", on: "link_visits", columns: ["linkId", "visitedAt"])
			try db.create(index: "idx_link_visits_source", on: "link_visits", columns: ["sourceBrowser", "sourceKind"])

			try db.create(table: "link_groups") { table in
				table.column("linkId", .text)
					.notNull()
					.references("links", onDelete: .cascade)
				table.column("groupId", .text)
					.notNull()
					.references("groups", onDelete: .cascade)
				table.column("assignmentType", .text).notNull()
				table.column("pinnedToTop", .boolean).notNull().defaults(to: false)
				table.column("createdAt", .datetime).notNull()
				table.column("updatedAt", .datetime).notNull()
				table.primaryKey(["linkId", "groupId"])
				table.check(sql: "assignmentType in ('rule', 'manualInclude', 'manualExclude')")
			}

			try db.create(index: "idx_link_groups_group", on: "link_groups", columns: ["groupId"])

			try db.create(table: "deleted_urls") { table in
				table.column("normalizedUrl", .text).primaryKey()
				table.column("originalUrl", .text)
				table.column("deletedAt", .datetime).notNull()
			}

			try db.create(table: "browser_sources") { table in
				table.column("linkId", .text)
					.notNull()
					.references("links", onDelete: .cascade)
				table.column("browser", .text).notNull()
				table.column("sourceKind", .text).notNull()
				table.column("firstSeenAt", .datetime).notNull()
				table.column("lastSeenAt", .datetime).notNull()
				table.primaryKey(["linkId", "browser", "sourceKind"])
			}

			try db.create(table: "themes") { table in
				table.column("id", .text).primaryKey()
				table.column("name", .text).notNull()
				table.column("type", .text).notNull()
				table.column("tokens", .text).notNull()
				table.column("createdAt", .datetime).notNull()
				table.column("updatedAt", .datetime).notNull()
				table.check(sql: "type in ('dark', 'light')")
			}

			try db.create(table: "sync_runs") { table in
				table.column("id", .text).primaryKey()
				table.column("startedAt", .datetime).notNull()
				table.column("finishedAt", .datetime)
				table.column("status", .text).notNull()
				table.column("browser", .text)
				table.column("importedCount", .integer).notNull().defaults(to: 0)
				table.column("errorMessage", .text)
				table.check(sql: "status in ('running', 'succeeded', 'failed', 'cancelled')")
			}
		}

		migrator.registerMigration("v1_seed_default_groups") { db in
			try DefaultGroupSeeder().seed(in: db)
		}

		migrator.registerMigration("v1_refresh_default_groups") { db in
			try DefaultGroupSeeder().seed(in: db, ids: ["group-ai-chat", "group-twitter"], updateExisting: false)
		}

		migrator.registerMigration("v1_refresh_default_ai_group_rules") { db in
			try DefaultGroupSeeder().seed(in: db, ids: ["group-ai"], updateExisting: true)
		}

		migrator.registerMigration("v1_refresh_default_ai_chat_group_rules") { db in
			try DefaultGroupSeeder().seed(in: db, ids: ["group-ai-chat"], updateExisting: true)
		}

		migrator.registerMigration("v1_link_group_pin_to_top") { db in
			if try db.tableExists("link_groups"),
			   try !db.columns(in: "link_groups").contains(where: { $0.name == "pinnedToTop" }) {
				try db.alter(table: "link_groups") { table in
					table.add(column: "pinnedToTop", .boolean).notNull().defaults(to: false)
				}
			}
		}

		migrator.registerMigration("v1_seed_default_themes") { db in
			try DefaultThemeSeeder().seed(in: db)
		}

		migrator.registerMigration("v1_refresh_expanded_default_theme_tokens") { db in
			try DefaultThemeSeeder().seed(in: db)
		}

		migrator.registerMigration("v1_expand_annotated_theme_tokens") { db in
			try DefaultThemeSeeder().seed(in: db)
		}

		migrator.registerMigration("v1_seed_social_default_group") { db in
			try DefaultGroupSeeder().seed(in: db, ids: ["group-social", "group-starred", "group-other"], updateExisting: true)
		}

		try migrator.migrate(writer)
	}
}

public struct DefaultGroupSeeder {
	private let encoder: JSONEncoder

	public init() {
		encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
	}

	public func seed(in db: Database, ids: Set<String>? = nil, updateExisting: Bool = true) throws {
		let now = Date()
		for seed in DefaultGroups.all {
			if let ids, !ids.contains(seed.id) {
				continue
			}
			let whitelist = try String(decoding: encoder.encode(seed.whitelist), as: UTF8.self)
			let blacklist = try String(decoding: encoder.encode(seed.blacklist), as: UTF8.self)
			let insertSQL = """
			INSERT \(updateExisting ? "" : "OR IGNORE") INTO groups (
				id, name, description, logic, whitelist, blacklist, color,
				preferredBrowser, isBuiltIn, isSpecial, sortOrder, createdAt, updatedAt
			)
			VALUES (?, ?, ?, ?, ?, ?, ?, NULL, ?, ?, ?, ?, ?)
			"""
			let updateSQL = """
			ON CONFLICT(id) DO UPDATE SET
				name = excluded.name,
				description = excluded.description,
				logic = excluded.logic,
				whitelist = excluded.whitelist,
				blacklist = excluded.blacklist,
				color = excluded.color,
				isBuiltIn = excluded.isBuiltIn,
				isSpecial = excluded.isSpecial,
				sortOrder = excluded.sortOrder,
				updatedAt = excluded.updatedAt
			"""
			try db.execute(
				sql: updateExisting ? "\(insertSQL)\n\(updateSQL)" : insertSQL,
				arguments: [
					seed.id,
					seed.name,
					seed.description,
					seed.logic,
					whitelist,
					blacklist,
					seed.color,
					seed.isBuiltIn,
					seed.isSpecial,
					seed.sortOrder,
					now,
					now
				]
			)
		}
	}
}
