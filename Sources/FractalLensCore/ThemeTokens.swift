import Foundation
import GRDB

public struct ThemeTokens: Codable, Equatable, Sendable {
	public var primaryBackground: String
	public var alternateSurface: String
	public var tertiarySurface: String
	public var backupSurface: String
	public var browserSyncPanelBackground: String
	public var consolePanelBackground: String
	public var primaryBorder: String
	public var modalBorder: String
	public var primaryButtonBackground: String
	public var primaryButtonBorder: String
	public var primaryButtonText: String
	public var primaryButtonHoverBackground: String
	public var primaryButtonHoverBorder: String
	public var alternateButtonBackground: String
	public var alternateButtonBorder: String
	public var alternateButtonText: String
	public var alternateButtonHoverBorder: String
	public var alternateButtonHoverText: String
	public var textPrimary: String
	public var textSecondary: String
	public var textTertiary: String
	public var fontFamily: String
	public var fontSizeSetting: FontSizeSetting
	public var bodySize: Double
	public var labelSize: Double
	public var headerSize: Double
	public var buttonSize: Double
	public var smallBodySize: Double
	public var smallLabelSize: Double
	public var smallHeaderSize: Double
	public var smallButtonSize: Double
	public var bigBodySize: Double
	public var bigLabelSize: Double
	public var bigHeaderSize: Double
	public var bigButtonSize: Double
	public var bodyLineHeight: Double
	public var headerLineHeight: Double
	public var labelLineHeight: Double
	public var buttonLineHeight: Double
	public var bodyWeight: Double
	public var headerWeight: Double
	public var labelWeight: Double
	public var buttonWeight: Double
	public var letterSpacing: Double
	public var colorPrimary: String
	public var colorSecondary: String
	public var colorButtonText: String
	public var colorButtonFill: String
	public var colorButtonFillDark: String
	public var colorLowest: String
	public var colorPanel: String
	public var colorPanel2: String
	public var colorMainSurface: String
	public var colorBorder: String
	public var colorBorderCard: String
	public var colorTheme: String
	public var colorCardLink: String
	public var colorCardFill: String

	private enum CodingKeys: String, CodingKey {
		case primaryBackground
		case alternateSurface
		case tertiarySurface
		case backupSurface
		case browserSyncPanelBackground
		case consolePanelBackground
		case primaryBorder
		case modalBorder
		case primaryButtonBackground
		case primaryButtonBorder
		case primaryButtonText
		case primaryButtonHoverBackground
		case primaryButtonHoverBorder
		case alternateButtonBackground
		case alternateButtonBorder
		case alternateButtonText
		case alternateButtonHoverBorder
		case alternateButtonHoverText
		case textPrimary
		case textSecondary
		case textTertiary
		case fontFamily
		case fontSizeSetting
		case bodySize
		case labelSize
		case headerSize
		case buttonSize
		case smallBodySize
		case smallLabelSize
		case smallHeaderSize
		case smallButtonSize
		case bigBodySize
		case bigLabelSize
		case bigHeaderSize
		case bigButtonSize
		case bodyLineHeight
		case headerLineHeight
		case labelLineHeight
		case buttonLineHeight
		case bodyWeight
		case headerWeight
		case labelWeight
		case buttonWeight
		case letterSpacing
		case colorPrimary
		case colorSecondary
		case colorButtonText
		case colorButtonFill
		case colorButtonFillDark
		case colorLowest
		case colorPanel
		case colorPanel2
		case colorMainSurface
		case colorBorder
		case colorBorderCard
		case colorTheme
		case colorCardLink
		case colorCardFill
	}

	public init(
		primaryBackground: String,
		alternateSurface: String,
		tertiarySurface: String,
		backupSurface: String,
		browserSyncPanelBackground: String,
		consolePanelBackground: String,
		primaryBorder: String,
		modalBorder: String,
		primaryButtonBackground: String,
		primaryButtonBorder: String,
		primaryButtonText: String,
		primaryButtonHoverBackground: String,
		primaryButtonHoverBorder: String,
		alternateButtonBackground: String,
		alternateButtonBorder: String,
		alternateButtonText: String,
		alternateButtonHoverBorder: String,
		alternateButtonHoverText: String,
		textPrimary: String,
		textSecondary: String,
		textTertiary: String,
		fontFamily: String = "Google Sans",
		fontSizeSetting: FontSizeSetting = .default,
		bodySize: Double = 16,
		labelSize: Double = 13,
		headerSize: Double = 20,
		buttonSize: Double = 14,
		smallBodySize: Double = 14,
		smallLabelSize: Double = 11,
		smallHeaderSize: Double = 17,
		smallButtonSize: Double = 12,
		bigBodySize: Double = 18,
		bigLabelSize: Double = 14,
		bigHeaderSize: Double = 24,
		bigButtonSize: Double = 16,
		bodyLineHeight: Double = 1.4,
		headerLineHeight: Double = 1.1,
		labelLineHeight: Double = 1.1,
		buttonLineHeight: Double = 1.1,
		bodyWeight: Double = 400,
		headerWeight: Double = 600,
		labelWeight: Double = 400,
		buttonWeight: Double = 400,
		letterSpacing: Double = 0,
		colorPrimary: String? = nil,
		colorSecondary: String? = nil,
		colorButtonText: String? = nil,
		colorButtonFill: String? = nil,
		colorButtonFillDark: String? = nil,
		colorLowest: String? = nil,
		colorPanel: String? = nil,
		colorPanel2: String? = nil,
		colorMainSurface: String? = nil,
		colorBorder: String? = nil,
		colorBorderCard: String? = nil,
		colorTheme: String? = nil,
		colorCardLink: String? = nil,
		colorCardFill: String? = nil
	) {
		self.primaryBackground = primaryBackground
		self.alternateSurface = alternateSurface
		self.tertiarySurface = tertiarySurface
		self.backupSurface = backupSurface
		self.browserSyncPanelBackground = browserSyncPanelBackground
		self.consolePanelBackground = consolePanelBackground
		self.primaryBorder = primaryBorder
		self.modalBorder = modalBorder
		self.primaryButtonBackground = primaryButtonBackground
		self.primaryButtonBorder = primaryButtonBorder
		self.primaryButtonText = primaryButtonText
		self.primaryButtonHoverBackground = primaryButtonHoverBackground
		self.primaryButtonHoverBorder = primaryButtonHoverBorder
		self.alternateButtonBackground = alternateButtonBackground
		self.alternateButtonBorder = alternateButtonBorder
		self.alternateButtonText = alternateButtonText
		self.alternateButtonHoverBorder = alternateButtonHoverBorder
		self.alternateButtonHoverText = alternateButtonHoverText
		self.textPrimary = textPrimary
		self.textSecondary = textSecondary
		self.textTertiary = textTertiary
		self.fontFamily = fontFamily
		self.fontSizeSetting = fontSizeSetting
		self.bodySize = bodySize
		self.labelSize = labelSize
		self.headerSize = headerSize
		self.buttonSize = buttonSize
		self.smallBodySize = smallBodySize
		self.smallLabelSize = smallLabelSize
		self.smallHeaderSize = smallHeaderSize
		self.smallButtonSize = smallButtonSize
		self.bigBodySize = bigBodySize
		self.bigLabelSize = bigLabelSize
		self.bigHeaderSize = bigHeaderSize
		self.bigButtonSize = bigButtonSize
		self.bodyLineHeight = bodyLineHeight
		self.headerLineHeight = headerLineHeight
		self.labelLineHeight = labelLineHeight
		self.buttonLineHeight = buttonLineHeight
		self.bodyWeight = bodyWeight
		self.headerWeight = headerWeight
		self.labelWeight = labelWeight
		self.buttonWeight = buttonWeight
		self.letterSpacing = letterSpacing
		let fallback = ThemeTokens.designFallbacks(forPrimaryBackground: primaryBackground)
		self.colorPrimary = colorPrimary ?? textPrimary
		self.colorSecondary = colorSecondary ?? textSecondary
		self.colorButtonText = colorButtonText ?? alternateButtonText
		self.colorButtonFill = colorButtonFill ?? fallback.colorButtonFill
		self.colorButtonFillDark = colorButtonFillDark ?? alternateButtonBackground
		self.colorLowest = colorLowest ?? backupSurface
		self.colorPanel = colorPanel ?? alternateSurface
		self.colorPanel2 = colorPanel2 ?? primaryBackground
		self.colorMainSurface = colorMainSurface ?? tertiarySurface
		self.colorBorder = colorBorder ?? primaryBorder
		self.colorBorderCard = colorBorderCard ?? modalBorder
		self.colorTheme = colorTheme ?? primaryButtonBackground
		self.colorCardLink = colorCardLink ?? textSecondary
		self.colorCardFill = colorCardFill ?? fallback.colorCardFill
	}

	public init(from decoder: Decoder) throws {
		let values = try decoder.container(keyedBy: CodingKeys.self)
		let primaryBackground = try values.decodeIfPresent(String.self, forKey: .primaryBackground) ?? "#121212"
		let fallback = ThemeTokens.designFallbacks(forPrimaryBackground: primaryBackground)
		self.init(
			primaryBackground: primaryBackground,
			alternateSurface: try values.decodeIfPresent(String.self, forKey: .alternateSurface) ?? "#151515",
			tertiarySurface: try values.decodeIfPresent(String.self, forKey: .tertiarySurface) ?? "#0F100F",
			backupSurface: try values.decodeIfPresent(String.self, forKey: .backupSurface) ?? "#111111",
			browserSyncPanelBackground: try values.decodeIfPresent(String.self, forKey: .browserSyncPanelBackground) ?? "#0E0E0E",
			consolePanelBackground: try values.decodeIfPresent(String.self, forKey: .consolePanelBackground) ?? "#0E0E0E",
			primaryBorder: try values.decodeIfPresent(String.self, forKey: .primaryBorder) ?? "#2A2A2A",
			modalBorder: try values.decodeIfPresent(String.self, forKey: .modalBorder) ?? "#484848",
			primaryButtonBackground: try values.decodeIfPresent(String.self, forKey: .primaryButtonBackground) ?? "#1E7509",
			primaryButtonBorder: try values.decodeIfPresent(String.self, forKey: .primaryButtonBorder) ?? "#1E7509",
			primaryButtonText: try values.decodeIfPresent(String.self, forKey: .primaryButtonText) ?? "#FFFFFF",
			primaryButtonHoverBackground: try values.decodeIfPresent(String.self, forKey: .primaryButtonHoverBackground) ?? "#2AA00D",
			primaryButtonHoverBorder: try values.decodeIfPresent(String.self, forKey: .primaryButtonHoverBorder) ?? "#2AA00D",
			alternateButtonBackground: try values.decodeIfPresent(String.self, forKey: .alternateButtonBackground) ?? "#323232",
			alternateButtonBorder: try values.decodeIfPresent(String.self, forKey: .alternateButtonBorder) ?? "#323232",
			alternateButtonText: try values.decodeIfPresent(String.self, forKey: .alternateButtonText) ?? "#DBDBDB",
			alternateButtonHoverBorder: try values.decodeIfPresent(String.self, forKey: .alternateButtonHoverBorder) ?? "#1E7509",
			alternateButtonHoverText: try values.decodeIfPresent(String.self, forKey: .alternateButtonHoverText) ?? "#FFFFFF",
			textPrimary: try values.decodeIfPresent(String.self, forKey: .textPrimary) ?? "#FFFFFF",
			textSecondary: try values.decodeIfPresent(String.self, forKey: .textSecondary) ?? "#959595",
			textTertiary: try values.decodeIfPresent(String.self, forKey: .textTertiary) ?? "#1E7509",
			fontFamily: try values.decodeIfPresent(String.self, forKey: .fontFamily) ?? "Google Sans",
			fontSizeSetting: try values.decodeIfPresent(FontSizeSetting.self, forKey: .fontSizeSetting) ?? .default,
			bodySize: try values.decodeIfPresent(Double.self, forKey: .bodySize) ?? 16,
			labelSize: try values.decodeIfPresent(Double.self, forKey: .labelSize) ?? 13,
			headerSize: try values.decodeIfPresent(Double.self, forKey: .headerSize) ?? 20,
			buttonSize: try values.decodeIfPresent(Double.self, forKey: .buttonSize) ?? 14,
			smallBodySize: try values.decodeIfPresent(Double.self, forKey: .smallBodySize) ?? 14,
			smallLabelSize: try values.decodeIfPresent(Double.self, forKey: .smallLabelSize) ?? 11,
			smallHeaderSize: try values.decodeIfPresent(Double.self, forKey: .smallHeaderSize) ?? 17,
			smallButtonSize: try values.decodeIfPresent(Double.self, forKey: .smallButtonSize) ?? 12,
			bigBodySize: try values.decodeIfPresent(Double.self, forKey: .bigBodySize) ?? 18,
			bigLabelSize: try values.decodeIfPresent(Double.self, forKey: .bigLabelSize) ?? 14,
			bigHeaderSize: try values.decodeIfPresent(Double.self, forKey: .bigHeaderSize) ?? 24,
			bigButtonSize: try values.decodeIfPresent(Double.self, forKey: .bigButtonSize) ?? 16,
			bodyLineHeight: try values.decodeIfPresent(Double.self, forKey: .bodyLineHeight) ?? 1.4,
			headerLineHeight: try values.decodeIfPresent(Double.self, forKey: .headerLineHeight) ?? 1.1,
			labelLineHeight: try values.decodeIfPresent(Double.self, forKey: .labelLineHeight) ?? 1.1,
			buttonLineHeight: try values.decodeIfPresent(Double.self, forKey: .buttonLineHeight) ?? 1.1,
			bodyWeight: try values.decodeIfPresent(Double.self, forKey: .bodyWeight) ?? 400,
			headerWeight: try values.decodeIfPresent(Double.self, forKey: .headerWeight) ?? 600,
			labelWeight: try values.decodeIfPresent(Double.self, forKey: .labelWeight) ?? 400,
			buttonWeight: try values.decodeIfPresent(Double.self, forKey: .buttonWeight) ?? 400,
			letterSpacing: try values.decodeIfPresent(Double.self, forKey: .letterSpacing) ?? 0,
			colorPrimary: try values.decodeIfPresent(String.self, forKey: .colorPrimary) ?? fallback.colorPrimary,
			colorSecondary: try values.decodeIfPresent(String.self, forKey: .colorSecondary) ?? fallback.colorSecondary,
			colorButtonText: try values.decodeIfPresent(String.self, forKey: .colorButtonText) ?? fallback.colorButtonText,
			colorButtonFill: try values.decodeIfPresent(String.self, forKey: .colorButtonFill) ?? fallback.colorButtonFill,
			colorButtonFillDark: try values.decodeIfPresent(String.self, forKey: .colorButtonFillDark) ?? fallback.colorButtonFillDark,
			colorLowest: try values.decodeIfPresent(String.self, forKey: .colorLowest) ?? fallback.colorLowest,
			colorPanel: try values.decodeIfPresent(String.self, forKey: .colorPanel) ?? fallback.colorPanel,
			colorPanel2: try values.decodeIfPresent(String.self, forKey: .colorPanel2) ?? fallback.colorPanel2,
			colorMainSurface: try values.decodeIfPresent(String.self, forKey: .colorMainSurface) ?? fallback.colorMainSurface,
			colorBorder: try values.decodeIfPresent(String.self, forKey: .colorBorder) ?? fallback.colorBorder,
			colorBorderCard: try values.decodeIfPresent(String.self, forKey: .colorBorderCard) ?? fallback.colorBorderCard,
			colorTheme: try values.decodeIfPresent(String.self, forKey: .colorTheme) ?? fallback.colorTheme,
			colorCardLink: try values.decodeIfPresent(String.self, forKey: .colorCardLink) ?? fallback.colorCardLink,
			colorCardFill: try values.decodeIfPresent(String.self, forKey: .colorCardFill) ?? fallback.colorCardFill
		)
	}

	private static func designFallbacks(forPrimaryBackground primaryBackground: String) -> DesignFallbacks {
		isLight(primaryBackground)
			? DesignFallbacks.light
			: DesignFallbacks.dark
	}

	private static func isLight(_ hex: String) -> Bool {
		let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
		guard cleaned.count == 6, let value = Int(cleaned, radix: 16) else {
			return false
		}
		let red = Double((value >> 16) & 0xff) / 255
		let green = Double((value >> 8) & 0xff) / 255
		let blue = Double(value & 0xff) / 255
		return (0.2126 * red + 0.7152 * green + 0.0722 * blue) > 0.55
	}
}

private struct DesignFallbacks {
	var colorPrimary: String
	var colorSecondary: String
	var colorButtonText: String
	var colorButtonFill: String
	var colorButtonFillDark: String
	var colorLowest: String
	var colorPanel: String
	var colorPanel2: String
	var colorMainSurface: String
	var colorBorder: String
	var colorBorderCard: String
	var colorTheme: String
	var colorCardLink: String
	var colorCardFill: String

	static let dark = DesignFallbacks(
		colorPrimary: "#FFFFFF",
		colorSecondary: "#959595",
		colorButtonText: "#E7E7E7",
		colorButtonFill: "#E7E7E7",
		colorButtonFillDark: "#404040",
		colorLowest: "#070807",
		colorPanel: "#0E0E0E",
		colorPanel2: "#121212",
		colorMainSurface: "#080808",
		colorBorder: "#1B1B1B",
		colorBorderCard: "#313131",
		colorTheme: "#338917",
		colorCardLink: "#616161",
		colorCardFill: "#BABABA"
	)

	static let light = DesignFallbacks(
		colorPrimary: "#171616",
		colorSecondary: "#6B6B6B",
		colorButtonText: "#171616",
		colorButtonFill: "#555555",
		colorButtonFillDark: "#EDECE7",
		colorLowest: "#FFFFFF",
		colorPanel: "#F4F3EE",
		colorPanel2: "#FAFAFA",
		colorMainSurface: "#FDFDFC",
		colorBorder: "#EAEAEA",
		colorBorderCard: "#CFCFCF",
		colorTheme: "#338917",
		colorCardLink: "#6B6B6B",
		colorCardFill: "#555555"
	)
}

public enum FontSizeSetting: String, Codable, CaseIterable, Sendable {
	case small
	case `default`
	case big
}

public enum DefaultThemes {
	public static let darkID = "theme-default-dark"
	public static let lightID = "theme-default-light"

	public static let dark = ThemeTokens(
		primaryBackground: "#121212",
		alternateSurface: "#151515",
		tertiarySurface: "#0F100F",
		backupSurface: "#111111",
		browserSyncPanelBackground: "#0E0E0E",
		consolePanelBackground: "#0E0E0E",
		primaryBorder: "#2A2A2A",
		modalBorder: "#484848",
		primaryButtonBackground: "#1E7509",
		primaryButtonBorder: "#1E7509",
		primaryButtonText: "#FFFFFF",
		primaryButtonHoverBackground: "#2AA00D",
		primaryButtonHoverBorder: "#2AA00D",
		alternateButtonBackground: "#323232",
		alternateButtonBorder: "#323232",
		alternateButtonText: "#DBDBDB",
		alternateButtonHoverBorder: "#1E7509",
		alternateButtonHoverText: "#FFFFFF",
		textPrimary: "#FFFFFF",
		textSecondary: "#959595",
		textTertiary: "#1E7509",
		colorPrimary: "#FFFFFF",
		colorSecondary: "#959595",
		colorButtonText: "#E7E7E7",
		colorButtonFill: "#E7E7E7",
		colorButtonFillDark: "#404040",
		colorLowest: "#070807",
		colorPanel: "#0E0E0E",
		colorPanel2: "#121212",
		colorMainSurface: "#080808",
		colorBorder: "#1B1B1B",
		colorBorderCard: "#313131",
		colorTheme: "#338917",
		colorCardLink: "#616161",
		colorCardFill: "#BABABA"
	)

	public static let light = ThemeTokens(
		primaryBackground: "#FDFDFC",
		alternateSurface: "#F4F3EE",
		tertiarySurface: "#FFFFFF",
		backupSurface: "#EDECE7",
		browserSyncPanelBackground: "#FAFAFA",
		consolePanelBackground: "#FAFAFA",
		primaryBorder: "#EAEAEA",
		modalBorder: "#CFCFCF",
		primaryButtonBackground: "#1E7509",
		primaryButtonBorder: "#1E7509",
		primaryButtonText: "#171616",
		primaryButtonHoverBackground: "#2AA00D",
		primaryButtonHoverBorder: "#2AA00D",
		alternateButtonBackground: "#323232",
		alternateButtonBorder: "#323232",
		alternateButtonText: "#171616",
		alternateButtonHoverBorder: "#1E7509",
		alternateButtonHoverText: "#171616",
		textPrimary: "#171616",
		textSecondary: "#6B6B6B",
		textTertiary: "#1E7509",
		colorPrimary: "#171616",
		colorSecondary: "#6B6B6B",
		colorButtonText: "#171616",
		colorButtonFill: "#555555",
		colorButtonFillDark: "#EDECE7",
		colorLowest: "#FFFFFF",
		colorPanel: "#F4F3EE",
		colorPanel2: "#FAFAFA",
		colorMainSurface: "#FDFDFC",
		colorBorder: "#EAEAEA",
		colorBorderCard: "#CFCFCF",
		colorTheme: "#338917",
		colorCardLink: "#6B6B6B",
		colorCardFill: "#555555"
	)
}

public struct ThemeTokenStore: Sendable {
	private let encoder: JSONEncoder
	private let decoder: JSONDecoder

	public init() {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
		self.encoder = encoder
		decoder = JSONDecoder()
	}

	public func encode(_ tokens: ThemeTokens) throws -> String {
		try String(decoding: encoder.encode(tokens), as: UTF8.self)
	}

	public func decode(_ value: String) throws -> ThemeTokens {
		try decoder.decode(ThemeTokens.self, from: Data(value.utf8))
	}
}

public struct DefaultThemeSeeder {
	private let store = ThemeTokenStore()

	public init() {}

	public func seed(in db: Database) throws {
		let now = Date()
		let seeds: [(id: String, name: String, type: ThemeMode, tokens: ThemeTokens)] = [
			(DefaultThemes.darkID, "Default Dark", .dark, DefaultThemes.dark),
			(DefaultThemes.lightID, "Default Light", .light, DefaultThemes.light)
		]
		for seed in seeds {
			try db.execute(
				sql: """
				INSERT INTO themes (id, name, type, tokens, createdAt, updatedAt)
				VALUES (?, ?, ?, ?, ?, ?)
				ON CONFLICT(id) DO UPDATE SET
					name = excluded.name,
					type = excluded.type,
					tokens = excluded.tokens,
					updatedAt = excluded.updatedAt
				""",
				arguments: [seed.id, seed.name, seed.type.rawValue, try store.encode(seed.tokens), now, now]
			)
		}
	}
}
