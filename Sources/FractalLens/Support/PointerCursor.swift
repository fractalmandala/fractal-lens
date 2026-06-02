import AppKit
import SwiftUI

private struct PointerCursorModifier: ViewModifier {
	var isEnabled: Bool
	@State private var isHovering = false

	func body(content: Content) -> some View {
		content
			.onHover { hovering in
				guard isEnabled else { return }
				if hovering {
					NSCursor.pointingHand.push()
					isHovering = true
				} else if isHovering {
					NSCursor.pop()
					isHovering = false
				}
			}
			.onDisappear {
				if isHovering {
					NSCursor.pop()
					isHovering = false
				}
			}
	}
}

extension View {
	func pointerCursor(_ isEnabled: Bool = true) -> some View {
		modifier(PointerCursorModifier(isEnabled: isEnabled))
	}
}
