import AppKit
import FractalLensCore
import SwiftUI

struct MainContentView: View {
	@Bindable var model: AppShellModel
	@State private var browserSyncDragStart: Double?
	@State private var consoleDragStart: Double?

	var body: some View {
		VStack(spacing: 0) {
			if model.showBrowserSyncPanel {
				SyncControlPanel(model: model)
					.frame(height: model.browserSyncPanelHeight)
					.frame(maxWidth: .infinity)
					.background(Color(hex: model.currentThemeTokens.colorPanel2))
				PanelResizeHandle(label: "Resize Browser Sync panel", tokens: model.currentThemeTokens) { translation in
					if browserSyncDragStart == nil {
						browserSyncDragStart = model.browserSyncPanelHeight
					}
					model.browserSyncPanelHeight = clamped(
						(browserSyncDragStart ?? model.browserSyncPanelHeight) + translation,
						to: model.browserSyncPanelHeightRange
					)
				} onEnded: {
					browserSyncDragStart = nil
				}
			} else {
				CollapsedPanelBar(title: "Browser Sync", shortcut: "⌘B", tokens: model.currentThemeTokens) {
					model.showBrowserSyncPanel = true
				}
				Divider()
			}
			ContentSurface(model: model)
				.frame(maxHeight: .infinity)
			if model.showConsolePanel {
				PanelResizeHandle(label: "Resize Console panel", tokens: model.currentThemeTokens) { translation in
					if consoleDragStart == nil {
						consoleDragStart = model.consolePanelHeight
					}
					model.consolePanelHeight = clamped(
						(consoleDragStart ?? model.consolePanelHeight) - translation,
						to: model.consolePanelHeightRange
					)
				} onEnded: {
					consoleDragStart = nil
				}
				SyncConsoleView(model: model)
					.frame(height: model.consolePanelHeight)
					.frame(maxWidth: .infinity)
					.background(Color(hex: model.currentThemeTokens.colorPanel2))
			} else {
				Divider()
				CollapsedPanelBar(title: "Console", shortcut: "⌘J", tokens: model.currentThemeTokens) {
					model.showConsolePanel = true
				}
			}
		}
		.background(Color(hex: model.currentThemeTokens.colorMainSurface))
		.overlay(
			Rectangle()
				.stroke(Color(hex: model.currentThemeTokens.colorBorder), lineWidth: 1)
		)
	}

	private func clamped(_ value: Double, to range: ClosedRange<Double>) -> Double {
		min(range.upperBound, max(range.lowerBound, value))
	}
}

struct PanelResizeHandle: View {
	var label: String
	var tokens: ThemeTokens? = nil
	var onChanged: (Double) -> Void
	var onEnded: () -> Void
	@State private var isHovering = false

	var body: some View {
		ZStack {
			Rectangle()
				.fill(handleColor.opacity(isHovering ? 0.14 : 0.07))
			Capsule()
				.fill(handleColor.opacity(isHovering ? 0.42 : 0.26))
				.frame(width: 56, height: 4)
		}
			.frame(height: 14)
			.contentShape(Rectangle())
			.gesture(
				DragGesture(minimumDistance: 1)
					.onChanged { value in
						onChanged(value.translation.height)
					}
					.onEnded { _ in
						onEnded()
					}
			)
			.onHover { hovering in
				isHovering = hovering
				if hovering {
					NSCursor.resizeUpDown.push()
				} else {
					NSCursor.pop()
				}
			}
			.accessibilityLabel(label)
			.accessibilityHint("Drag vertically to resize this panel")
	}

	private var handleColor: Color {
		Color(hex: tokens?.colorPrimary ?? DefaultThemes.dark.colorPrimary)
	}
}

struct SyncControlPanel: View {
	@Bindable var model: AppShellModel

	var body: some View {
		ScrollView(.vertical) {
			VStack(alignment: .leading, spacing: 16) {
				HStack(alignment: .top, spacing: 16) {
					VStack(alignment: .leading, spacing: 4) {
						Text("Browser Sync")
							.font(.system(size: 16, weight: .semibold))
							.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
						Text("Sync imports up to \(model.syncRecordCap.formatted()) records per run.")
							.font(.system(size: 10, weight: .regular))
							.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
					}
					Spacer()
					HStack(spacing: 16) {
						BrowserHistoryToggle(
							isOn: $model.includeHistory,
							tokens: model.currentThemeTokens
						)
						.disabled(model.isSyncing)
						BrowserSyncRangeMenu(model: model)
							.disabled(model.isSyncing)
						BrowserPanelButton(
							title: "Start Sync",
							iconName: "icon-sync",
							tokens: model.currentThemeTokens
						) {
							model.beginSync()
						}
						.keyboardShortcut("r", modifiers: .command)
						.disabled(!model.canStartSync)
						if model.isSyncing {
							BrowserPanelButton(
								title: "Cancel Sync",
								iconName: "icon-sync-cancel",
								tokens: model.currentThemeTokens
							) {
								model.cancelSync()
							}
						}
						Button {
							model.showBrowserSyncPanel = false
						} label: {
							Image(systemName: "xmark")
								.font(.system(size: 16, weight: .regular))
								.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
						}
						.buttonStyle(.plain)
						.pointerCursor()
						.help("Close Browser Sync")
					}
				}

				VStack(alignment: .leading, spacing: 16) {
					ForEach(SourceBrowser.allCases, id: \.self) { browser in
						BrowserPanelItemRow(model: model, browser: browser)
					}
				}

				if model.progress.isActive || model.isSyncing {
					VStack(alignment: .leading, spacing: 6) {
						HStack {
							Text(model.progress.title)
								.font(.system(size: 14, weight: .semibold))
								.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
							Spacer()
							Text(model.progress.fraction, format: .percent.precision(.fractionLength(0)))
								.font(.system(size: 10, weight: .regular).monospacedDigit())
								.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
						}
						ProgressView(value: model.progress.fraction)
						Text(model.progress.detail)
							.font(.system(size: 10, weight: .regular))
							.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
							.frame(maxWidth: .infinity, alignment: .leading)
				}
			}
		}
			.padding(16)
			.frame(maxWidth: .infinity, alignment: .topLeading)
		}
		.scrollIndicators(.visible)
	}
}

private struct BrowserPanelItemRow: View {
	@Bindable var model: AppShellModel
	var browser: SourceBrowser

	var body: some View {
		HStack(spacing: 16) {
			BrowserSelectionCheckbox(
				isSelected: model.selectedBrowsers.contains(browser),
				isDisabled: model.isSyncing,
				tokens: model.currentThemeTokens
			) {
				model.toggleBrowser(browser, selected: !model.selectedBrowsers.contains(browser))
			}
			Text(browser.rawValue)
				.font(.system(size: 14, weight: .regular))
				.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
				.frame(width: 128, alignment: .leading)
				.lineLimit(1)
			Text(model.browserStatus(browser))
				.font(.system(size: 14, weight: .regular))
				.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
				.frame(width: 116, alignment: .leading)
				.lineLimit(1)
				.truncationMode(.middle)
			BrowserChooseButton(
				title: "Choose App or Folder...",
				tokens: model.currentThemeTokens
			) {
				model.chooseSource(for: browser)
			}
			.disabled(model.isSyncing)
			Spacer(minLength: 0)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

private struct BrowserSelectionCheckbox: View {
	var isSelected: Bool
	var isDisabled: Bool
	var tokens: ThemeTokens
	var action: () -> Void

	var body: some View {
		Button(action: action) {
			ZStack {
				Rectangle()
					.fill(Color(hex: isSelected ? tokens.colorTheme : tokens.colorLowest))
					.overlay(
						Rectangle()
							.stroke(Color(hex: tokens.colorBorder), lineWidth: isSelected ? 0 : 1)
					)
				if isSelected {
					Image(systemName: "checkmark")
						.font(.system(size: 11, weight: .semibold))
						.foregroundStyle(Color(hex: tokens.colorPrimary))
				}
			}
			.frame(width: 16, height: 16)
			.opacity(isDisabled ? 0.45 : 1)
		}
		.buttonStyle(.plain)
		.disabled(isDisabled)
		.pointerCursor(!isDisabled)
		.accessibilityLabel(isSelected ? "Deselect browser" : "Select browser")
	}
}

private struct BrowserPanelButton: View {
	var title: String
	var iconName: String
	var tokens: ThemeTokens
	var action: () -> Void

	@State private var isHovering = false

	var body: some View {
		Button(action: action) {
			HStack(spacing: 4) {
				BrowserPanelTemplateIcon(name: iconName)
					.frame(width: 16, height: 16)
					.foregroundStyle(iconColor)
				Text(title)
					.font(.system(size: 10, weight: .regular))
					.foregroundStyle(textColor)
					.lineLimit(1)
			}
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.onHover { isHovering = $0 }
		.pointerCursor()
	}

	private var iconColor: Color {
		Color(hex: isHovering ? tokens.colorPrimary : tokens.colorButtonFill)
	}

	private var textColor: Color {
		Color(hex: isHovering ? tokens.colorPrimary : tokens.colorButtonText)
	}
}

private struct BrowserHistoryToggle: View {
	@Binding var isOn: Bool
	var tokens: ThemeTokens
	@State private var isHovering = false

	var body: some View {
		Button {
			isOn.toggle()
		} label: {
			HStack(spacing: 4) {
				Text("Include history")
					.font(.system(size: 10, weight: .regular))
					.foregroundStyle(Color(hex: isHovering ? tokens.colorPrimary : tokens.colorButtonText))
					.lineLimit(1)
				ZStack(alignment: isOn ? .trailing : .leading) {
					Capsule()
						.fill(Color(hex: tokens.colorPrimary))
						.frame(width: 36, height: 16)
					Circle()
						.fill(Color(hex: tokens.colorTheme))
						.frame(width: 14, height: 14)
						.padding(.horizontal, 1)
				}
				.frame(width: 36, height: 16)
			}
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.onHover { isHovering = $0 }
		.pointerCursor()
	}
}

private struct BrowserChooseButton: View {
	var title: String
	var tokens: ThemeTokens
	var action: () -> Void
	@Environment(\.isEnabled) private var isEnabled
	@State private var isHovering = false

	var body: some View {
		Button(action: action) {
			Text(title)
				.font(.system(size: 12, weight: .regular))
				.foregroundStyle(Color(hex: tokens.colorPrimary))
				.lineLimit(1)
				.padding(4)
				.background(buttonBackground, in: RoundedRectangle(cornerRadius: 2))
		}
		.buttonStyle(.plain)
		.onHover { isHovering = $0 }
		.pointerCursor(isEnabled)
	}

	private var buttonBackground: Color {
		Color(hex: isHovering && isEnabled ? tokens.colorTheme : tokens.colorButtonFillDark)
	}
}

private struct BrowserSyncRangeMenu: View {
	@Bindable var model: AppShellModel
	@Environment(\.isEnabled) private var isEnabled
	@State private var isHovering = false
	@State private var isPresented = false

	var body: some View {
		Button {
			isPresented.toggle()
		} label: {
			HStack(spacing: 6) {
				Image(systemName: "chevron.down")
					.font(.system(size: 10, weight: .regular))
					.foregroundStyle(chevronColor)
				Text(model.browserSyncTimeRange.label)
					.font(.system(size: 10, weight: .regular))
					.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
					.lineLimit(1)
			}
			.padding(.horizontal, 8)
			.padding(.vertical, 4)
			.background(Color(hex: model.currentThemeTokens.colorLowest), in: RoundedRectangle(cornerRadius: 4))
			.overlay(
				RoundedRectangle(cornerRadius: 4)
					.stroke(Color(hex: model.currentThemeTokens.colorBorder), lineWidth: 1)
			)
		}
		.buttonStyle(.plain)
		.fixedSize()
		.onHover { isHovering = $0 }
		.pointerCursor(isEnabled)
		.popover(isPresented: $isPresented, arrowEdge: .bottom) {
			VStack(alignment: .leading, spacing: 4) {
				ForEach(BrowserSyncTimeRange.allCases, id: \.self) { range in
					Button {
						model.browserSyncTimeRange = range
						isPresented = false
					} label: {
						HStack {
							Text(range.label)
								.font(.system(size: 12, weight: .regular))
								.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
							Spacer()
							if model.browserSyncTimeRange == range {
								Image(systemName: "checkmark")
									.font(.system(size: 10, weight: .regular))
									.foregroundStyle(Color(hex: model.currentThemeTokens.colorTheme))
							}
						}
						.padding(.horizontal, 8)
						.padding(.vertical, 5)
						.frame(width: 150, alignment: .leading)
					}
					.buttonStyle(.plain)
					.pointerCursor()
				}
			}
			.padding(6)
			.background(Color(hex: model.currentThemeTokens.colorPanel2))
		}
		.accessibilityLabel("Sync time period")
	}

	private var chevronColor: Color {
		Color(hex: isHovering && isEnabled ? model.currentThemeTokens.colorPrimary : model.currentThemeTokens.colorButtonFill)
	}
}

private struct BrowserPanelTemplateIcon: View {
	var name: String

	var body: some View {
		if let image = BrowserPanelBundledIcon.image(named: name) {
			Image(nsImage: image)
				.resizable()
				.renderingMode(.template)
				.scaledToFit()
		} else {
			Image(systemName: "questionmark.square")
				.resizable()
				.renderingMode(.template)
				.scaledToFit()
		}
	}
}

private enum BrowserPanelBundledIcon {
	static func image(named name: String) -> NSImage? {
		let url = Bundle.main.url(
			forResource: name,
			withExtension: "pdf",
			subdirectory: "Icons"
		) ?? Bundle.module.url(
			forResource: name,
			withExtension: "pdf",
			subdirectory: "Icons"
		)
		guard let image = url.flatMap(NSImage.init(contentsOf:)) else {
			return nil
		}
		image.isTemplate = true
		return image
	}
}

struct ContentSurface: View {
	@Bindable var model: AppShellModel

	var body: some View {
		VStack(spacing: 0) {
			ContentToolbar(model: model)
			Divider()
				.overlay(Color(hex: model.currentThemeTokens.colorBorder))
			Group {
				if model.isGlobalSearchActive {
					GlobalSearchView(model: model)
				} else {
					switch model.selectedTab {
					case .history:
						LinkCollectionView(model: model, links: model.currentLinks(), emptyTitle: "No history yet")
					case .time:
						TimeView(model: model, sections: model.currentTimeSections())
					case .group:
						LinkCollectionView(model: model, links: model.currentLinks(), emptyTitle: "No links in this group")
					}
				}
			}
			if model.canLoadMoreCurrentTab {
				Divider()
				Button {
					Task { await model.loadMoreCurrentTab() }
				} label: {
					Label("Load More", systemImage: "arrow.down.circle")
				}
				.buttonStyle(.borderless)
				.padding(.vertical, 8)
			}
		}
		.background(Color(hex: model.currentThemeTokens.colorMainSurface))
	}
}

struct ContentToolbar: View {
	@Bindable var model: AppShellModel
	@FocusState private var searchFocused: Bool

	var body: some View {
		HStack(spacing: 14) {
			HStack(spacing: 8) {
				TextField(model.isGlobalSearchActive ? "Search all links" : "Search current tab", text: searchBinding)
					.textFieldStyle(.roundedBorder)
					.frame(minWidth: 180, idealWidth: 180, maxWidth: 220)
					.focused($searchFocused)
				Picker("Search scope", selection: searchScopeBinding) {
					Text("This Tab").tag(false)
					Text("All Links").tag(true)
				}
				.pickerStyle(.segmented)
				.labelsHidden()
				.frame(width: 142)
				.accessibilityLabel("Search scope")
			}
			.frame(minWidth: 330, idealWidth: 360, maxWidth: 380, alignment: .leading)

			Spacer()

			if case .group(let id) = model.selectedTab {
				HStack(spacing: 6) {
					Text("Sort")
						.font(.system(size: 12, weight: .semibold))
						.fixedSize(horizontal: true, vertical: false)
					Picker("Sort", selection: Binding(
						get: { model.groupSortOptions[id] ?? .mostRecent },
						set: { model.groupSortOptions[id] = $0; Task { try? await model.reloadContent() } }
					)) {
						ForEach(SortOption.allCases) { option in
							Text(option.rawValue).tag(option)
						}
					}
					.labelsHidden()
					.frame(width: 116)
				}
				.frame(minWidth: 150, alignment: .trailing)
			}

			HStack(spacing: 6) {
				Text("View")
					.font(.system(size: 12, weight: .semibold))
					.fixedSize(horizontal: true, vertical: false)
				Picker("View", selection: Binding(
					get: { model.viewMode(for: model.selectedTab) },
					set: { model.setViewMode($0, for: model.selectedTab) }
				)) {
					Image(systemName: "list.bullet").tag(ViewMode.list)
					Image(systemName: "square.grid.2x2").tag(ViewMode.grid)
				}
				.pickerStyle(.segmented)
				.labelsHidden()
				.frame(width: 70)
				.accessibilityLabel("View mode")
			}
			.frame(minWidth: 108, alignment: .trailing)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 8)
		.fixedSize(horizontal: false, vertical: true)
		.frame(minHeight: 43, idealHeight: 43, maxHeight: 80, alignment: .center)
		.background(Color(hex: model.currentThemeTokens.colorMainSurface))
		.onReceive(NotificationCenter.default.publisher(for: .focusCurrentSearch)) { _ in
			if model.isGlobalSearchActive {
				model.clearGlobalSearch()
			}
			searchFocused = true
		}
		.onReceive(NotificationCenter.default.publisher(for: .activateGlobalSearch)) { _ in
			searchFocused = true
		}
	}

	private var searchBinding: Binding<String> {
		Binding(
			get: { model.isGlobalSearchActive ? model.globalSearchText : model.searchText },
			set: { value in
				if model.isGlobalSearchActive {
					model.globalSearchText = value
					Task { await model.refreshGlobalSearch() }
				} else {
					model.searchText = value
				}
			}
		)
	}

	private var searchScopeBinding: Binding<Bool> {
		Binding(
			get: { model.isGlobalSearchActive },
			set: { useGlobalSearch in
				if useGlobalSearch {
					model.activateGlobalSearch()
				} else {
					model.clearGlobalSearch()
				}
			}
		)
	}
}

struct GlobalSearchView: View {
	@Bindable var model: AppShellModel

	var body: some View {
		if model.globalSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
			EmptyStateView(model: model, title: "Search all links", systemImage: "magnifyingglass")
		} else if model.globalSearchSections.isEmpty {
			EmptyStateView(model: model, title: "No global results", systemImage: "magnifyingglass")
		} else {
			List {
				ForEach(model.globalSearchSections) { section in
					Section(section.title) {
						ForEach(section.links) { link in
							LinkRowView(model: model, link: link)
						}
					}
				}
			}
			.listStyle(.inset)
		}
	}
}

struct SyncConsoleView: View {
	@Bindable var model: AppShellModel

	var body: some View {
		VStack(alignment: .leading, spacing: 16) {
			HStack {
				Text("Console")
					.font(.system(size: 16, weight: .semibold))
					.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
				Spacer()
				Button {
					model.showConsolePanel = false
				} label: {
					Image(systemName: "xmark")
						.font(.system(size: 16, weight: .regular))
						.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
				}
				.buttonStyle(.plain)
				.pointerCursor()
				.help("Close Console")
			}
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 4) {
					ForEach(model.syncLog) { entry in
						Text("[\(entry.timestamp.formatted(date: .omitted, time: .standard))] \(entry.message)")
							.font(.caption.monospaced())
							.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
							.frame(maxWidth: .infinity, alignment: .leading)
					}
					if model.syncLog.isEmpty {
						Text("Sync updates will appear here.")
							.font(.caption)
							.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
							.frame(maxWidth: .infinity, alignment: .leading)
					}
				}
				.padding(8)
				.frame(maxWidth: .infinity, alignment: .topLeading)
				.background(Color(hex: model.currentThemeTokens.colorLowest))
				.overlay(
					RoundedRectangle(cornerRadius: 2)
						.stroke(Color(hex: model.currentThemeTokens.colorBorderCard), lineWidth: 1)
				)
			}
		}
		.padding(16)
		.background(Color(hex: model.currentThemeTokens.colorPanel2))
	}
}

struct CollapsedPanelBar: View {
	var title: String
	var shortcut: String
	var tokens: ThemeTokens
	var action: () -> Void
	@State private var isHovering = false

	var body: some View {
		HStack {
			Text(title)
				.font(.system(size: 12, weight: .regular))
				.foregroundStyle(Color(hex: tokens.colorPrimary))
			Text(shortcut)
				.font(.system(size: 12, weight: .regular).monospaced())
				.foregroundStyle(Color(hex: tokens.colorSecondary))
			Spacer()
			Button {
				action()
			} label: {
				Text("Open")
					.font(.system(size: 12, weight: .regular))
					.foregroundStyle(Color(hex: tokens.colorPrimary))
					.padding(4)
					.background(
						Color(hex: isHovering ? tokens.colorTheme : tokens.colorButtonFillDark),
						in: RoundedRectangle(cornerRadius: 2)
					)
			}
			.buttonStyle(.plain)
			.onHover { isHovering = $0 }
			.pointerCursor()
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 8)
		.background(Color(hex: tokens.colorPanel2))
	}
}
