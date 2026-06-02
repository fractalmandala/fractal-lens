import AppKit
import CoreText
import SwiftUI

@main
struct FractalLensApp: App {
	@NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

	var body: some Scene {
		WindowGroup("Fractal Lens", id: "main") {
			AppShellView()
				.frame(minWidth: 900, minHeight: 600)
		}
		.commands {
			CommandGroup(after: .newItem) {
				Button("Add Link") {
					NotificationCenter.default.post(name: .openAddLinkModal, object: nil)
				}
				.keyboardShortcut("n", modifiers: .command)
				Divider()
				Button("Global Search") {
					NotificationCenter.default.post(name: .activateGlobalSearch, object: nil)
				}
				.keyboardShortcut("f", modifiers: [.command, .shift])
				Button("Focus Current Search") {
					NotificationCenter.default.post(name: .focusCurrentSearch, object: nil)
				}
				.keyboardShortcut("f", modifiers: .command)
				Divider()
				Button("Preferences...") {
					NotificationCenter.default.post(name: .openSettings, object: nil)
				}
				.keyboardShortcut(",", modifiers: .command)
				Divider()
				Button("Close") {
					NotificationCenter.default.post(name: .closeCurrentModal, object: nil)
				}
				.keyboardShortcut("w", modifiers: .command)
				Button("Dismiss") {
					NotificationCenter.default.post(name: .closeCurrentModal, object: nil)
				}
				.keyboardShortcut(.escape, modifiers: [])
				Button("Delete Selected Link") {
					NotificationCenter.default.post(name: .deleteSelectedLink, object: nil)
				}
				.keyboardShortcut(.delete, modifiers: .command)
				Divider()
				Button("Toggle Browser Sync") {
					NotificationCenter.default.post(name: .toggleBrowserSyncPanel, object: nil)
				}
				.keyboardShortcut("b", modifiers: .command)
				Button("Toggle Console") {
					NotificationCenter.default.post(name: .toggleConsolePanel, object: nil)
				}
				.keyboardShortcut("j", modifiers: .command)
				Divider()
				Button("Export Fractal Lens Archive...") {
					NotificationCenter.default.post(name: .exportBackupArchive, object: nil)
				}
				.keyboardShortcut("e", modifiers: [.command, .shift])
				Button("Import Fractal Lens Archive...") {
					NotificationCenter.default.post(name: .importBackupArchive, object: nil)
				}
				.keyboardShortcut("i", modifiers: [.command, .shift])
				Divider()
				ForEach(1...9, id: \.self) { index in
					Button("Switch to Tab \(index)") {
						NotificationCenter.default.post(name: .switchToTabIndex, object: index)
					}
					.keyboardShortcut(KeyEquivalent(Character("\(index)")), modifiers: .command)
				}
			}
		}

		MenuBarExtra("Fractal Lens", systemImage: "link.circle") {
			Button("Open Fractal Lens") {
				NSApp.activate(ignoringOtherApps: true)
				for window in NSApp.windows where window.identifier?.rawValue.contains("FractalLens") == true || window.title == "Fractal Lens" {
					window.makeKeyAndOrderFront(nil)
				}
			}
			Divider()
			Button("Quit Fractal Lens") {
				NSApp.terminate(nil)
			}
		}
	}
}

final class AppDelegate: NSObject, NSApplicationDelegate {
	func applicationDidFinishLaunching(_ notification: Notification) {
		registerBundledFonts()
		NSApp.setActivationPolicy(.regular)
		NSApp.activate(ignoringOtherApps: true)
	}

	func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
		false
	}

	private func registerBundledFonts() {
		for filename in ["GoogleSans-VariableFont", "GoogleSans-Italic-VariableFont"] {
			guard let url = Bundle.main.url(forResource: filename, withExtension: "ttf", subdirectory: "Fonts") else { continue }
			CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
		}
	}
}

extension Notification.Name {
	static let openAddLinkModal = Notification.Name("FractalLensOpenAddLinkModal")
	static let closeCurrentModal = Notification.Name("FractalLensCloseCurrentModal")
	static let toggleBrowserSyncPanel = Notification.Name("FractalLensToggleBrowserSyncPanel")
	static let toggleConsolePanel = Notification.Name("FractalLensToggleConsolePanel")
	static let activateGlobalSearch = Notification.Name("FractalLensActivateGlobalSearch")
	static let focusCurrentSearch = Notification.Name("FractalLensFocusCurrentSearch")
	static let openSettings = Notification.Name("FractalLensOpenSettings")
	static let switchToTabIndex = Notification.Name("FractalLensSwitchToTabIndex")
	static let deleteSelectedLink = Notification.Name("FractalLensDeleteSelectedLink")
	static let exportBackupArchive = Notification.Name("FractalLensExportBackupArchive")
	static let importBackupArchive = Notification.Name("FractalLensImportBackupArchive")
}
