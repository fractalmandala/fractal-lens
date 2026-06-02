import Foundation

public struct FractalLensAppSettings: Codable, Equatable, Sendable {
	public var selectedThemeID: String?
	public var selectedThemeMode: ThemeMode
	public var defaultMarkdownExportDirectory: String?
	public var globalViewMode: ViewMode
	public var lastSelectedTabID: String?
	public var lastExtensionGroupName: String?

	public init(
		selectedThemeID: String? = nil,
		selectedThemeMode: ThemeMode = .dark,
		defaultMarkdownExportDirectory: String? = nil,
		globalViewMode: ViewMode = .list,
		lastSelectedTabID: String? = nil,
		lastExtensionGroupName: String? = nil
	) {
		self.selectedThemeID = selectedThemeID
		self.selectedThemeMode = selectedThemeMode
		self.defaultMarkdownExportDirectory = defaultMarkdownExportDirectory
		self.globalViewMode = globalViewMode
		self.lastSelectedTabID = lastSelectedTabID
		self.lastExtensionGroupName = lastExtensionGroupName
	}

	public static let defaults = FractalLensAppSettings()
}

public enum ThemeMode: String, Codable, CaseIterable, Sendable {
	case dark
	case light
}

public enum ViewMode: String, Codable, CaseIterable, Sendable {
	case grid
	case list
}

public final class AppSettingsStore {
	private let userDefaults: UserDefaults
	private let key: String
	private let encoder = JSONEncoder()
	private let decoder = JSONDecoder()

	public init(userDefaults: UserDefaults = .standard, key: String = "FractalLensAppSettings") {
		self.userDefaults = userDefaults
		self.key = key
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
	}

	public func load() -> FractalLensAppSettings {
		guard let data = userDefaults.data(forKey: key) else {
			return .defaults
		}
		return (try? decoder.decode(FractalLensAppSettings.self, from: data)) ?? .defaults
	}

	public func save(_ settings: FractalLensAppSettings) throws {
		let data = try encoder.encode(settings)
		userDefaults.set(data, forKey: key)
	}

	public func exportData() throws -> Data {
		try encoder.encode(load())
	}
}
