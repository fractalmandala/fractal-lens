import AppKit
import SwiftUI

struct WindowStateReader: NSViewRepresentable {
	func makeNSView(context: Context) -> NSView {
		let view = NSView()
		DispatchQueue.main.async {
			guard let window = view.window else { return }
			context.coordinator.attach(to: window)
		}
		return view
	}

	func updateNSView(_ nsView: NSView, context: Context) {}

	func makeCoordinator() -> Coordinator {
		Coordinator()
	}

	final class Coordinator {
		private var observers: [NSObjectProtocol] = []

		func attach(to window: NSWindow) {
			let defaults = UserDefaults.standard
			let frameKey = "FractalLens.windowFrame"
			if let frameString = defaults.string(forKey: frameKey) {
				let frame = NSRectFromString(frameString)
				if !frame.isEmpty {
					window.setFrame(frame, display: true)
				}
			}
			let save: (Notification) -> Void = { notification in
				guard let window = notification.object as? NSWindow else { return }
				defaults.set(NSStringFromRect(window.frame), forKey: frameKey)
			}
			observers.append(NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: window, queue: .main, using: save))
			observers.append(NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: window, queue: .main, using: save))
		}

		deinit {
			for observer in observers {
				NotificationCenter.default.removeObserver(observer)
			}
		}
	}
}
