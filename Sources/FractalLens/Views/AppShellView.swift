import AppKit
import FractalLensCore
import SwiftUI

struct AppShellView: View {
	@State private var model = AppShellModel()

	var body: some View {
		ZStack {
			HSplitView {
				SidebarView(model: model)
					.frame(width: 260)
				MainContentView(model: model)
					.frame(minWidth: 560)
				if model.showThemeEditor {
					ThemeEditorSidebar(model: model)
						.frame(minWidth: 320, idealWidth: 320, maxWidth: 720)
				}
			}
			if let route = model.modalRoute {
				ModalOverlayView(model: model, route: route)
			}
		}
		.tint(Color(hex: model.currentThemeTokens.colorTheme))
		.font(model.currentThemeTokens.rootFont)
		.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
		.background(Color(hex: model.currentThemeTokens.colorMainSurface))
		.background(WindowStateReader())
		.overlay(alignment: .bottom) {
			VStack(spacing: 10) {
				if let toast = model.toast {
					ToastView(toast: toast, tokens: model.currentThemeTokens)
				}
				if let banner = model.undoBanner {
					UndoBannerView(model: model, banner: banner)
				}
			}
			.padding(.bottom, 18)
		}
		.alert("Fractal Lens", isPresented: errorPresented) {
			Button("OK") { model.errorMessage = nil }
		} message: {
			Text(model.errorMessage ?? "")
		}
		.task {
			await model.start()
		}
		.onReceive(NotificationCenter.default.publisher(for: .openAddLinkModal)) { _ in
			model.beginAddLink()
		}
		.onReceive(NotificationCenter.default.publisher(for: .closeCurrentModal)) { _ in
			model.dismissTopmostOverlay()
		}
		.onReceive(NotificationCenter.default.publisher(for: .toggleBrowserSyncPanel)) { _ in
			model.showBrowserSyncPanel.toggle()
		}
		.onReceive(NotificationCenter.default.publisher(for: .toggleConsolePanel)) { _ in
			model.showConsolePanel.toggle()
		}
		.onReceive(NotificationCenter.default.publisher(for: .activateGlobalSearch)) { _ in
			model.activateGlobalSearch()
		}
		.onReceive(NotificationCenter.default.publisher(for: .openSettings)) { _ in
			model.showThemeEditor = true
		}
		.onReceive(NotificationCenter.default.publisher(for: .switchToTabIndex)) { notification in
			if let index = notification.object as? Int {
				model.switchToTab(atOneBasedIndex: index)
			}
		}
		.onReceive(NotificationCenter.default.publisher(for: .deleteSelectedLink)) { _ in
			model.requestDeleteSelectedLink()
		}
		.onReceive(NotificationCenter.default.publisher(for: .exportBackupArchive)) { _ in
			Task { await model.exportBackupArchive() }
		}
		.onReceive(NotificationCenter.default.publisher(for: .importBackupArchive)) { _ in
			Task { await model.importBackupArchive() }
		}
		.onOpenURL { url in
			Task { await model.handleExternalURL(url) }
		}
		.onDrop(of: [.url, .text], isTargeted: nil) { providers in
			handleDrop(providers)
		}
	}

	private var errorPresented: Binding<Bool> {
		Binding(
			get: { model.errorMessage != nil },
			set: { presented in
				if !presented {
					model.errorMessage = nil
				}
			}
		)
	}

	private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
		guard let provider = providers.first else { return false }
		if provider.hasItemConformingToTypeIdentifier("public.url") {
			loadDroppedURL(from: provider)
			return true
		}
		loadDroppedText(from: provider)
		return true
	}

	private func loadDroppedURL(from provider: NSItemProvider) {
		provider.loadItem(forTypeIdentifier: "public.url", options: nil) { item, _ in
			let stringValue = (item as? URL)?.absoluteString
				?? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
				?? ""
			Task { @MainActor in
				model.beginAddLink(url: stringValue)
			}
		}
	}

	private func loadDroppedText(from provider: NSItemProvider) {
		provider.loadItem(forTypeIdentifier: "public.text", options: nil) { item, _ in
			let stringValue = (item as? String)
				?? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
				?? ""
			Task { @MainActor in
				model.beginAddLink(url: stringValue)
			}
		}
	}
}

struct ModalOverlayView: View {
	@Bindable var model: AppShellModel
	var route: ModalRoute
	@State private var escapeMonitor: Any?

	var body: some View {
		ZStack {
			Color(hex: model.currentThemeTokens.colorLowest).opacity(0.72)
				.ignoresSafeArea()
				.contentShape(Rectangle())
				.onTapGesture {
					model.dismissTopmostOverlay()
				}
			modalContent
				.background(
					Color(hex: model.currentThemeTokens.colorPanel2),
					in: RoundedRectangle(cornerRadius: 8)
				)
				.overlay(
					RoundedRectangle(cornerRadius: 8)
						.stroke(Color(hex: model.currentThemeTokens.colorBorder), lineWidth: 1)
				)
				.shadow(color: Color(hex: model.currentThemeTokens.colorLowest).opacity(0.38), radius: 24, y: 12)
				.contentShape(Rectangle())
				.onTapGesture {}
		}
		.zIndex(10)
		.onExitCommand {
			model.dismissTopmostOverlay()
		}
		.onAppear {
			escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
				if event.keyCode == 53 {
					model.dismissTopmostOverlay()
					return nil
				}
				return event
			}
		}
		.onDisappear {
			if let escapeMonitor {
				NSEvent.removeMonitor(escapeMonitor)
				self.escapeMonitor = nil
			}
		}
	}

	@ViewBuilder
	private var modalContent: some View {
		switch route {
		case .addLink:
			LinkEditorView(model: model, draft: model.externalAddDraft ?? LinkDraft(url: model.prefilledAddURL), title: "Add Link")
		case .editLink(let item):
			LinkEditorView(model: model, draft: LinkDraft(item: item), title: "Edit Link")
		case .createGroup:
			GroupEditorView(model: model, draft: GroupDraft(), title: "Create Group")
		case .editGroup(let item):
			GroupEditorView(model: model, draft: GroupDraft(item: item), title: "Edit Group")
		}
	}
}

struct SidebarView: View {
	@Bindable var model: AppShellModel

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			HStack(spacing: 10) {
				Image(systemName: "link.circle.fill")
					.font(.system(size: 16, weight: .semibold))
					.foregroundStyle(Color(hex: model.currentThemeTokens.colorTheme))
				Text("Fractal Lens")
					.font(.system(size: 16, weight: .semibold))
			}
			.frame(height: 42)
			.padding(.horizontal, 16)

			LazyVGrid(columns: sidebarActionColumns, alignment: .leading, spacing: 16) {
				SidebarActionButton(title: "Add Group", iconName: "icon-group", tokens: model.currentThemeTokens) {
					model.modalRoute = .createGroup
				}
				.accessibilityLabel("Add Group")
				SidebarActionButton(title: "Add Link", iconName: "icon-link", tokens: model.currentThemeTokens) {
					model.beginAddLink()
				}
				.keyboardShortcut("n", modifiers: .command)
				.accessibilityLabel("Add Link")
				SidebarActionButton(title: "Themer", iconName: "icon-themer", tokens: model.currentThemeTokens) {
					model.showThemeEditor.toggle()
				}
				.accessibilityLabel("Theme Editor")
				SidebarActionButton(title: "History", iconName: "icon-history", tokens: model.currentThemeTokens) {
					model.selectedTab = .history
				}
				.accessibilityLabel("History")
				SidebarActionButton(title: "Views", iconName: "icon-time", tokens: model.currentThemeTokens) {
					model.selectedTab = .time
				}
				.accessibilityLabel("Views")
				SidebarActionButton(title: "Export", iconName: "icon-export", tokens: model.currentThemeTokens) {
					Task { await model.exportCurrentViewJSON() }
				}
				.accessibilityLabel("Export")
			}
			.padding(.horizontal, 16)
			.padding(.top, 32)
			.padding(.bottom, 24)

			Text("Groups")
				.font(.system(size: 10, weight: .regular))
				.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(.horizontal, 16)
				.padding(.bottom, 8)

			ScrollView {
				LazyVStack(alignment: .leading, spacing: 8) {
					ForEach(model.groups) { group in
						SidebarGroupRow(
							group: group,
							tokens: model.currentThemeTokens,
							isSelected: model.selectedTab == .group(group.id)
						) {
							model.selectedTab = .group(group.id)
						}
						.contextMenu {
							Button("Edit Group") { model.modalRoute = .editGroup(group) }
							Button("Delete Group", role: .destructive) { model.requestDeleteGroup(group) }
								.disabled(group.isSpecial)
						}
						.frame(maxWidth: .infinity, alignment: .leading)
					}
				}
				.padding(.horizontal, 16)
			}
			.background(Color.clear)

		}
		.background(Color(hex: model.currentThemeTokens.colorPanel))
		.overlay(alignment: .trailing) {
			Rectangle()
				.fill(Color(hex: model.currentThemeTokens.colorBorder))
				.frame(width: 1)
		}
	}

	private var sidebarActionColumns: [GridItem] {
		[
			GridItem(.flexible(), spacing: 16, alignment: .leading),
			GridItem(.flexible(), spacing: 16, alignment: .leading)
		]
	}
}

private struct SidebarActionButton: View {
	var title: String
	var iconName: String
	var tokens: ThemeTokens
	var action: () -> Void

	@State private var isHovering = false

	var body: some View {
		Button(action: action) {
			HStack(spacing: 4) {
				SidebarTemplateIcon(name: iconName)
					.frame(width: 16, height: 16)
					.foregroundStyle(iconColor)
				Text(title)
					.font(.system(size: 10, weight: .regular))
					.foregroundStyle(textColor)
					.lineLimit(1)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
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

private struct SidebarTemplateIcon: View {
	var name: String

	var body: some View {
		if let image = BundledSidebarIcon.image(named: name) {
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

private enum BundledSidebarIcon {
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

struct ToastView: View {
	var toast: ToastMessage
	var tokens: ThemeTokens

	var body: some View {
		Text(toast.message)
			.font(.subheadline.weight(.medium))
			.foregroundStyle(Color(hex: tokens.colorPrimary))
			.padding(.horizontal, 14)
			.padding(.vertical, 10)
			.background(background, in: RoundedRectangle(cornerRadius: 8))
			.shadow(radius: 8)
	}

	private var background: AnyShapeStyle {
		switch toast.kind {
		case .info:
			return AnyShapeStyle(Color(hex: tokens.colorPanel2).opacity(0.96))
		case .success:
			return AnyShapeStyle(Color(hex: tokens.colorTheme).opacity(0.48))
		case .error:
			return AnyShapeStyle(Color(hex: tokens.colorButtonFillDark).opacity(0.96))
		}
	}
}

private struct SidebarStaticRow: View {
	var title: String
	var detail: String
	var icon: String

	var body: some View {
		Label {
			VStack(alignment: .leading, spacing: 2) {
				Text(title)
					.font(.system(size: 13, weight: .semibold))
				Text(detail)
					.font(.system(size: 12, weight: .medium))
			}
		} icon: {
			Image(systemName: icon)
				.font(.system(size: 12, weight: .semibold))
		}
	}
}

private struct SidebarGroupRow: View {
	var group: SidebarGroupItem
	var tokens: ThemeTokens
	var isSelected: Bool
	var action: () -> Void

	@State private var isHovering = false

	var body: some View {
		Button(action: action) {
			HStack(spacing: 8) {
				indicator
				VStack(alignment: .leading, spacing: 2) {
					Text(group.name)
						.font(.system(size: 14, weight: .regular))
						.foregroundStyle(Color(hex: tokens.colorPrimary))
					Text("\(group.linkCount) links")
						.font(.system(size: 10, weight: .regular))
						.foregroundStyle(Color(hex: isSelected ? tokens.colorPrimary : tokens.colorSecondary))
				}
				Spacer()
				SidebarTemplateIcon(name: "icon-drag")
					.frame(width: 16, height: 16)
					.foregroundStyle(Color(hex: isHovering || isSelected ? tokens.colorPrimary : tokens.colorSecondary))
					.help("Drag to reorder")
			}
			.padding(8)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(rowBackground, in: RoundedRectangle(cornerRadius: rowCornerRadius))
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.onHover { isHovering = $0 }
		.pointerCursor()
	}

	@ViewBuilder
	private var indicator: some View {
		if isSelected {
			SidebarTemplateIcon(name: "icon-active")
				.frame(width: 16, height: 16)
				.foregroundStyle(Color(hex: tokens.colorPrimary))
		} else {
			Circle()
				.fill(Color(hex: group.color))
				.frame(width: 16, height: 16)
		}
	}

	private var rowBackground: Color {
		if isSelected {
			return Color(hex: SidebarColor.isValidHex(group.color) ? group.color : tokens.colorTheme)
		}
		if isHovering {
			return Color(hex: tokens.colorLowest)
		}
		return .clear
	}

	private var rowCornerRadius: CGFloat {
		isSelected || isHovering ? 4 : 0
	}
}

private enum SidebarColor {
	static func isValidHex(_ value: String) -> Bool {
		let cleaned = value.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
		return cleaned.count == 6 && cleaned.allSatisfy(\.isHexDigit)
	}
}
