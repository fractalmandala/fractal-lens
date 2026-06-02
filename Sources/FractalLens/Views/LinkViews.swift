import AppKit
import FractalLensCore
import SwiftUI

struct LinkCollectionView: View {
	@Bindable var model: AppShellModel
	var links: [LinkListItem]
	var emptyTitle: String

	var body: some View {
		Group {
			if links.isEmpty {
				EmptyStateView(model: model, title: emptyTitle, systemImage: "tray")
			} else if model.viewMode(for: model.selectedTab) == .grid {
				GeometryReader { proxy in
					ScrollView {
						LazyVGrid(columns: LinkGridLayout.columns(for: proxy.size.width), spacing: LinkGridLayout.gap) {
							ForEach(links) { link in
								LinkCardView(model: model, link: link, showsGroups: model.selectedTab != .history)
									.frame(maxWidth: .infinity)
							}
						}
						.padding(LinkGridLayout.outerPadding)
					}
				}
				.background(Color(hex: model.currentThemeTokens.colorMainSurface))
			} else {
				List {
					ForEach(links) { link in
						LinkRowView(model: model, link: link, showsGroups: model.selectedTab != .history)
					}
				}
				.listStyle(.inset)
			}
		}
	}
}

private enum LinkGridLayout {
	static let gap: CGFloat = 16
	static let minCardWidth: CGFloat = 190
	static let maxColumns = 4
	static let outerPadding: CGFloat = 16

	static func columns(for containerWidth: CGFloat) -> [GridItem] {
		let availableWidth = max(0, containerWidth - (outerPadding * 2))
		let rawCount = Int(floor((availableWidth + gap) / (minCardWidth + gap)))
		let count = min(maxColumns, max(1, rawCount))
		return Array(repeating: GridItem(.flexible(minimum: minCardWidth), spacing: gap), count: count)
	}
}

struct TimeView: View {
	@Bindable var model: AppShellModel
	var sections: [TimeSection]

	var body: some View {
		if sections.isEmpty {
			EmptyStateView(model: model, title: "No visits yet", systemImage: "calendar.badge.exclamationmark")
		} else {
			List {
				ForEach(sections) { section in
					DisclosureGroup {
						ForEach(section.links) { link in
							LinkRowView(model: model, link: link)
						}
					} label: {
						Text(section.title)
							.font(.headline)
					}
				}
			}
			.listStyle(.inset)
		}
	}
}

struct LinkCardView: View {
	@Bindable var model: AppShellModel
	var link: LinkListItem
	var showsGroups = true
	@State private var confirmDelete = false

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			ThumbnailView(link: link, size: .large, tokens: model.currentThemeTokens)
				.frame(height: 120)

			Text(link.title)
				.font(.system(size: 13, weight: .semibold))
				.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
				.lineLimit(2)
				.truncationMode(.tail)
				.frame(maxWidth: .infinity, minHeight: 34, alignment: .topLeading)
			Text(link.url)
				.font(.system(size: 10, weight: .medium))
				.foregroundStyle(Color(hex: model.currentThemeTokens.colorCardLink))
				.lineLimit(1)
				.truncationMode(.middle)
				.frame(maxWidth: .infinity, alignment: .leading)
			if let description = link.description, !description.isEmpty {
				Text(description)
					.font(.system(size: 11))
					.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
					.lineLimit(4)
					.truncationMode(.tail)
					.frame(maxWidth: .infinity, minHeight: 52, alignment: .topLeading)
			} else {
				Color.clear
					.frame(height: 52)
			}
			if showsGroups {
				GroupBadgeRow(names: link.groupNames, colors: link.groupColors, tokens: model.currentThemeTokens)
			}
			Spacer(minLength: 4)
			LinkActionBar(model: model, link: link, confirmDelete: $confirmDelete, showsPin: isGroupView, style: .card)
		}
		.padding(12)
		.frame(maxWidth: .infinity, minHeight: 352, alignment: .top)
		.background(Color(hex: model.currentThemeTokens.colorPanel2), in: RoundedRectangle(cornerRadius: cardCornerRadius))
		.overlay(cardBorder)
		.contentShape(Rectangle())
		.onTapGesture {
			model.selectLink(link)
			if NSEvent.modifierFlags.contains(.command) {
				Task { await model.open(link) }
			} else {
				model.modalRoute = .editLink(link)
			}
		}
		.pointerCursor()
		.confirmationDialog("Delete this link?", isPresented: $confirmDelete) {
			Button("Delete", role: .destructive) {
				model.requestDeleteLink(link)
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("It will no longer appear in any group. Links deleted from the app won't re-appear on re-import.")
		}
	}

	private var isGroupView: Bool {
		if case .group = model.selectedTab {
			return true
		}
		return false
	}

	private var selectionBorder: some View {
		RoundedRectangle(cornerRadius: cardCornerRadius)
			.stroke(model.selectedLinkID == link.id ? Color(hex: model.currentThemeTokens.colorTheme) : Color.clear, lineWidth: 2)
	}

	private var cardBorder: some View {
		RoundedRectangle(cornerRadius: cardCornerRadius)
			.stroke(model.selectedLinkID == link.id ? Color(hex: model.currentThemeTokens.colorTheme) : Color(hex: model.currentThemeTokens.colorBorderCard), lineWidth: model.selectedLinkID == link.id ? 2 : 1)
	}

	private var cardCornerRadius: CGFloat { 2 }
}

struct LinkRowView: View {
	@Bindable var model: AppShellModel
	var link: LinkListItem
	var showsGroups = true
	@State private var confirmDelete = false

	var body: some View {
		HStack(spacing: 10) {
			ThumbnailView(link: link, size: .small, tokens: model.currentThemeTokens)
			VStack(alignment: .leading, spacing: 4) {
				Text(link.title)
					.font(.body.weight(.medium))
					.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
					.lineLimit(1)
				if showsGroups {
					GroupBadgeRow(names: link.groupNames, colors: link.groupColors, tokens: model.currentThemeTokens)
				}
			}
			Spacer()
			Text(link.lastVisitedAt?.formatted(date: .abbreviated, time: .omitted) ?? "No date")
				.font(.caption)
				.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
				.frame(width: 88, alignment: .trailing)
			LinkActionBar(model: model, link: link, confirmDelete: $confirmDelete, showsPin: isGroupView)
		}
		.padding(.vertical, 4)
		.padding(.horizontal, 4)
		.background(model.selectedLinkID == link.id ? Color(hex: model.currentThemeTokens.colorTheme).opacity(0.16) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
		.contentShape(Rectangle())
		.onTapGesture {
			model.selectLink(link)
			if NSEvent.modifierFlags.contains(.command) {
				Task { await model.open(link) }
			} else {
				model.modalRoute = .editLink(link)
			}
		}
		.pointerCursor()
		.confirmationDialog("Delete this link?", isPresented: $confirmDelete) {
			Button("Delete", role: .destructive) {
				model.requestDeleteLink(link)
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("It will no longer appear in any group. Links deleted from the app won't re-appear on re-import.")
		}
	}

	private var isGroupView: Bool {
		if case .group = model.selectedTab {
			return true
		}
		return false
	}
}

struct ThumbnailView: View {
	enum Size {
		case small
		case large
	}

	var link: LinkListItem
	var size: Size
	var tokens: ThemeTokens

	var body: some View {
		Group {
			if let thumbnail = link.thumbnail, let url = URL(string: thumbnail) {
				AsyncImage(url: url) { phase in
					switch phase {
					case .success(let image):
						image
							.resizable()
							.scaledToFill()
					case .failure:
						fallback
					case .empty:
						ProgressView()
					@unknown default:
						fallback
					}
				}
			} else {
				fallback
			}
		}
		.frame(width: size == .large ? nil : dimension.width, height: dimension.height)
		.frame(maxWidth: size == .large ? .infinity : nil)
		.clipShape(RoundedRectangle(cornerRadius: size == .large ? 8 : 3))
		.background(Color(hex: tokens.colorLowest), in: RoundedRectangle(cornerRadius: size == .large ? 8 : 3))
	}

	private var fallback: some View {
		Group {
			if let image = BundledThumbnail.image(named: fallbackImageName) {
				Image(nsImage: image)
					.resizable()
					.scaledToFill()
			} else {
				Image(systemName: "link")
					.font(size == .large ? .title : .body)
					.foregroundStyle(Color(hex: tokens.colorSecondary))
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var fallbackImageName: String {
		let ids = Set(link.groupIDs)
		let names = Set(link.groupNames.map { $0.lowercased() })
		for candidate in fallbackCandidates {
			if ids.contains(candidate.groupID) || names.contains(candidate.groupName.lowercased()) {
				return candidate.imageName
			}
		}
		return "fractal-lens-thumbnail-default"
	}

	private var fallbackCandidates: [(groupID: String, groupName: String, imageName: String)] {
		[
			("group-youtube", "YouTube", "fractal-lens-thumbnail-youtube"),
			("group-starred", "Starred", "fractal-lens-thumbnail-starred"),
			("group-google", "Google", "fractal-lens-thumbnail-google"),
			("group-design-webdev", "Design & Webdev", "fractal-lens-thumbnail-design-and-webdev"),
			("group-ai", "AI", "fractal-lens-thumbnail-ai"),
			("group-svelte", "Svelte", "fractal-lens-thumbnail-svelte"),
			("group-ai-chat", "AI Chat", "fractal-lens-thumbnail-ai-chat"),
			("group-civitai", "Civitai", "fractal-lens-thumbnail-civitai"),
			("group-twitter", "Twitter", "fractal-lens-thumbnail-twitter"),
			("group-github", "GitHub", "fractal-lens-thumbnail-github"),
			("group-other", "Other", "fractal-lens-thumbnail-other")
		]
	}

	private var dimension: CGSize {
		switch size {
		case .small:
			CGSize(width: 16, height: 16)
		case .large:
			CGSize(width: 300, height: 120)
		}
	}
}

struct LinkActionBar: View {
	enum Style {
		case row
		case card
	}

	@Bindable var model: AppShellModel
	var link: LinkListItem
	@Binding var confirmDelete: Bool
	var showsPin = false
	var style: Style = .row

	var body: some View {
		HStack(spacing: style == .card ? 0 : 6) {
			if showsPin {
				Button {
					Task { await model.togglePinToTop(link) }
				} label: {
					actionLabel("Pin", systemImage: link.isPinnedToTop ? "pin.fill" : "pin")
				}
				.help(link.isPinnedToTop ? "Unpin from top" : "Pin to Top")
			}
			Menu {
				Button("Open") {
					Task { await model.open(link) }
				}
				Divider()
				ForEach(SourceBrowser.allCases, id: \.self) { browser in
					Button("Open in \(browser.rawValue)") {
						Task { await model.open(link, overrideBrowser: browser) }
					}
				}
			} label: {
				actionLabel("Open", systemImage: "safari")
			}
			.menuStyle(.borderlessButton)
			.help("Open in browser")
			Button {
				Task { await model.toggleStar(link) }
			} label: {
				actionLabel("Save", systemImage: link.isStarred ? "star.fill" : "star")
			}
			.help(link.isStarred ? "Unstar" : "Star")
			Button {
				Task { await model.exportMarkdown(link) }
			} label: {
				actionLabel("Drop", systemImage: "arrow.down.doc")
			}
			.help("Download as Markdown")
			Button {
				model.modalRoute = .editLink(link)
			} label: {
				actionLabel("Edit", systemImage: "pencil")
			}
			.help("Edit")
			Button(role: .destructive) {
				confirmDelete = true
			} label: {
				actionLabel("Delete", systemImage: "trash")
			}
			.help("Delete")
		}
		.buttonStyle(.borderless)
		.frame(maxWidth: style == .card ? .infinity : nil)
		.frame(height: style == .card ? 56 : nil, alignment: .center)
		.pointerCursor()
	}

	@ViewBuilder
	private func actionLabel(_ title: String, systemImage: String) -> some View {
		if style == .card {
			VStack(spacing: 4) {
				Image(systemName: systemImage)
					.font(.system(size: 12, weight: .semibold))
				Text(title)
					.font(.system(size: 8, weight: .semibold))
					.textCase(.uppercase)
					.lineLimit(1)
					.minimumScaleFactor(0.75)
			}
			.frame(maxWidth: .infinity)
			.foregroundStyle(Color(hex: model.currentThemeTokens.colorCardFill))
		} else {
			Image(systemName: systemImage)
		}
	}
}

struct GroupBadgeRow: View {
	var names: [String]
	var colors: [String] = []
	var tokens: ThemeTokens

	var body: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 4) {
				ForEach(Array(names.enumerated()), id: \.offset) { index, name in
					Text(name)
						.font(.system(size: 10, weight: .regular))
						.padding(.horizontal, 4)
						.padding(.vertical, 2)
						.foregroundStyle(Color(hex: tokens.colorPrimary))
						.background(badgeColor(at: index), in: RoundedRectangle(cornerRadius: 4))
				}
			}
		}
	}

	private func badgeColor(at index: Int) -> Color {
		guard colors.indices.contains(index) else {
			return Color(hex: tokens.colorButtonFillDark)
		}
		return Color(hex: colors[index])
	}
}

private enum BundledThumbnail {
	static func image(named name: String) -> NSImage? {
		let url = Bundle.main.url(
			forResource: name,
			withExtension: "png",
			subdirectory: "Thumbnails"
		) ?? Bundle.module.url(
			forResource: name,
			withExtension: "png",
			subdirectory: "Thumbnails"
		)
		return url.flatMap(NSImage.init(contentsOf:))
	}
}

struct EmptyStateView: View {
	@Bindable var model: AppShellModel
	var title: String
	var systemImage: String

	var body: some View {
		VStack(spacing: 10) {
			Image(systemName: systemImage)
				.font(.largeTitle)
				.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
			Text(title)
				.font(.headline)
				.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
}
