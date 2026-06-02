import FractalLensCore
import SwiftUI

extension ThemeTokens {
	var activeBodySize: Double {
		switch fontSizeSetting {
		case .small: smallBodySize
		case .default: bodySize
		case .big: bigBodySize
		}
	}

	var activeHeaderSize: Double {
		switch fontSizeSetting {
		case .small: smallHeaderSize
		case .default: headerSize
		case .big: bigHeaderSize
		}
	}

	var activeButtonSize: Double {
		switch fontSizeSetting {
		case .small: smallButtonSize
		case .default: buttonSize
		case .big: bigButtonSize
		}
	}

	var rootFont: Font {
		.custom(fontFamily, size: activeBodySize)
	}
}
