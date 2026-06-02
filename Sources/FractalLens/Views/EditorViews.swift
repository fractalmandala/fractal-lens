import FractalLensCore
import SwiftUI

struct LinkEditorView: View {
	@Bindable var model: AppShellModel
	@State var draft: LinkDraft
	var originalDraft: LinkDraft
	var title: String

	init(model: AppShellModel, draft: LinkDraft, title: String) {
		self.model = model
		self._draft = State(initialValue: draft)
		self.originalDraft = draft
		self.title = title
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 16) {
			Text(title)
				.font(.title2.weight(.semibold))
			Form {
				TextField("URL", text: $draft.url)
				TextField("Title", text: $draft.title)
				TextField("Description", text: $draft.description, axis: .vertical)
					.lineLimit(3)
				TextField("Thumbnail", text: $draft.thumbnail)
				Toggle("Starred", isOn: $draft.isStarred)
				if !model.groups.filter({ !$0.isSpecial }).isEmpty {
					Section("Groups") {
						ForEach(model.groups.filter { !$0.isSpecial }) { group in
							Toggle(group.name, isOn: Binding(
								get: { draft.groupIDs.contains(group.id) },
								set: { selected in
									if selected {
										draft.groupIDs.insert(group.id)
									} else {
										draft.groupIDs.remove(group.id)
									}
								}
							))
							.toggleStyle(.checkbox)
						}
					}
				}
			}
			HStack {
				Button("Undo") {
					draft = originalDraft
				}
				Spacer()
				Button("Cancel") {
					model.modalRoute = nil
				}
				Button("Save") {
					Task { await model.saveLink(draft) }
				}
				.keyboardShortcut(.defaultAction)
				.disabled(draft.url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
			}
		}
		.padding(24)
		.frame(width: 520)
	}
}

struct GroupEditorView: View {
	@Bindable var model: AppShellModel
	@State var draft: GroupDraft
	var originalDraft: GroupDraft
	var title: String

	init(model: AppShellModel, draft: GroupDraft, title: String) {
		self.model = model
		self._draft = State(initialValue: draft)
		self.originalDraft = draft
		self.title = title
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 16) {
			Text(title)
				.font(.title2.weight(.semibold))
			Form {
				TextField("Name", text: $draft.name)
				TextField("Description", text: $draft.description, axis: .vertical)
					.lineLimit(3)
				TextField("Logic", text: $draft.logic, axis: .vertical)
					.lineLimit(2)
				TextField("Color", text: $draft.color)
				Picker("Preferred Browser", selection: $draft.preferredBrowser) {
					Text("Default").tag(String?.none)
					ForEach(SourceBrowser.allCases, id: \.self) { browser in
						Text(browser.rawValue).tag(Optional(browser.rawValue))
					}
				}
				TextField("Whitelist rules", text: $draft.whitelistRulesText, axis: .vertical)
					.lineLimit(5)
				TextField("Blacklist rules", text: $draft.blacklistRulesText, axis: .vertical)
					.lineLimit(5)
			}
			HStack {
				Button("Undo") {
					draft = originalDraft
				}
				Spacer()
				Button("Cancel") {
					model.modalRoute = nil
				}
				Button("Save") {
					Task { await model.saveGroup(draft) }
				}
				.keyboardShortcut(.defaultAction)
				.disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
			}
		}
		.padding(24)
		.frame(width: 460)
	}
}

struct ThemeEditorSidebar: View {
	@Bindable var model: AppShellModel
	@State private var invalidColorFields: Set<String> = []

	var body: some View {
		VStack(alignment: .leading, spacing: 32) {
			HStack(alignment: .top) {
				Text("Theme Editor")
					.font(.system(size: 18, weight: .semibold))
					.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
				Spacer()
				Button {
					model.showThemeEditor = false
				} label: {
					Image(systemName: "xmark")
						.font(.system(size: 16, weight: .medium))
						.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
				}
				.buttonStyle(.plain)
				.pointerCursor()
			}

			ThemeSaveControls(model: model, saveDisabled: !invalidColorFields.isEmpty)
			ThemeColorGrid(model: model) { fieldID, valid in
				if valid {
					invalidColorFields.remove(fieldID)
				} else {
					invalidColorFields.insert(fieldID)
				}
			}
			.frame(maxHeight: .infinity, alignment: .top)
		}
		.padding(16)
		.background(Color(hex: model.currentThemeTokens.colorPanel))
		.overlay(alignment: .leading) {
			Rectangle()
				.fill(Color(hex: model.currentThemeTokens.colorBorder))
				.frame(width: 1)
		}
		.onChange(of: model.selectedThemeID) {
			invalidColorFields.removeAll()
		}
	}
}

private struct ThemeSaveControls: View {
	@Bindable var model: AppShellModel
	var saveDisabled: Bool
	@State private var saveHovering = false

	var body: some View {
		VStack(alignment: .leading, spacing: 16) {
			ThemeSelectorMenu(model: model)
			HStack(spacing: 16) {
				TextField("Enter Name...", text: $model.editableThemeName)
					.textFieldStyle(.plain)
					.font(.system(size: 12))
					.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
					.padding(.horizontal, 10)
					.frame(height: 32)
					.background(Color(hex: model.currentThemeTokens.colorLowest))
					.overlay(
						RoundedRectangle(cornerRadius: 2)
							.stroke(Color(hex: model.currentThemeTokens.colorBorder), lineWidth: 1)
					)
				HStack(spacing: 8) {
					Text("Type")
						.font(.system(size: 10))
						.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
					themeTypeButton(.dark, systemImage: "sun.max.fill")
					themeTypeButton(.light, systemImage: "moon.fill")
				}
			}
			Button {
				Task { await model.saveCurrentTheme() }
			} label: {
				Text("Save Theme")
					.font(.system(size: 12, weight: .regular))
					.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
					.frame(maxWidth: .infinity)
					.padding(.vertical, 5)
					.background(Color(hex: saveHovering && !saveDisabled ? model.currentThemeTokens.colorButtonFillDark : model.currentThemeTokens.colorTheme))
			}
			.buttonStyle(.plain)
			.disabled(saveDisabled)
			.opacity(saveDisabled ? 0.45 : 1)
			.onHover { saveHovering = $0 }
			.pointerCursor(!saveDisabled)
		}
	}

	private func themeTypeButton(_ mode: ThemeMode, systemImage: String) -> some View {
		Button {
			model.editableThemeMode = mode
		} label: {
			Image(systemName: systemImage)
				.font(.system(size: 16, weight: .medium))
				.foregroundStyle(Color(hex: model.editableThemeMode == mode ? model.currentThemeTokens.colorPrimary : model.currentThemeTokens.colorButtonFill))
				.frame(width: 16, height: 16)
		}
		.buttonStyle(.plain)
		.pointerCursor()
	}
}

private struct ThemeSelectorMenu: View {
	@Bindable var model: AppShellModel
	@State private var isHovering = false
	@State private var isPresented = false

	var body: some View {
		HStack(spacing: 8) {
			Text("Current Theme")
				.font(.system(size: 10))
				.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
			Button {
				isPresented.toggle()
			} label: {
				HStack {
					Text(currentThemeName)
						.font(.system(size: 12))
						.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
						.lineLimit(1)
					Spacer()
					Image(systemName: "chevron.down")
						.font(.system(size: 10, weight: .semibold))
						.foregroundStyle(Color(hex: isHovering ? model.currentThemeTokens.colorPrimary : model.currentThemeTokens.colorButtonFill))
				}
				.padding(.horizontal, 10)
				.frame(height: 32)
				.background(Color(hex: model.currentThemeTokens.colorLowest))
				.overlay(
					RoundedRectangle(cornerRadius: 2)
						.stroke(Color(hex: model.currentThemeTokens.colorBorder), lineWidth: 1)
				)
			}
			.buttonStyle(.plain)
			.onHover { isHovering = $0 }
			.pointerCursor()
			.popover(isPresented: $isPresented, arrowEdge: .bottom) {
				VStack(alignment: .leading, spacing: 10) {
					themeSection("Dark", themes: themes(of: .dark))
					themeSection("Light", themes: themes(of: .light))
				}
				.padding(8)
				.frame(width: 220)
				.background(Color(hex: model.currentThemeTokens.colorPanel2))
			}
		}
	}

	private func themeSection(_ title: String, themes: [FractalTheme]) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			Text(title)
				.font(.system(size: 10, weight: .regular))
				.foregroundStyle(Color(hex: model.currentThemeTokens.colorSecondary))
				.padding(.horizontal, 8)
			ForEach(themes, id: \.id) { theme in
				Button {
					model.selectTheme(theme)
					isPresented = false
				} label: {
					HStack {
						Text(theme.name)
							.font(.system(size: 12, weight: .regular))
							.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
							.lineLimit(1)
						Spacer()
						if theme.id == model.selectedThemeID {
							Image(systemName: "checkmark")
								.font(.system(size: 10, weight: .regular))
								.foregroundStyle(Color(hex: model.currentThemeTokens.colorTheme))
						}
					}
					.padding(.horizontal, 8)
					.padding(.vertical, 5)
					.frame(maxWidth: .infinity, alignment: .leading)
				}
				.buttonStyle(.plain)
				.pointerCursor()
			}
		}
	}

	private var currentThemeName: String {
		model.themes.first { $0.id == model.selectedThemeID }?.name ?? model.editableThemeName
	}

	private func themes(of mode: ThemeMode) -> [FractalTheme] {
		model.themes.filter { ThemeMode(rawValue: $0.type) == mode }
	}
}

private struct ThemeColorGrid: View {
	@Bindable var model: AppShellModel
	var onValidityChange: (String, Bool) -> Void

	var body: some View {
		GeometryReader { proxy in
			ScrollView {
				LazyVGrid(columns: columns(for: proxy.size.width), alignment: .leading, spacing: 16) {
					ForEach(ThemeColorDescriptor.all) { descriptor in
						ThemeColorField(
							descriptor: descriptor,
							value: Binding(
								get: { model.editableThemeTokens[keyPath: descriptor.keyPath] },
								set: { value in
									model.editableThemeTokens[keyPath: descriptor.keyPath] = value
									model.currentThemeTokens = model.editableThemeTokens
								}
							),
							tokens: model.currentThemeTokens,
							onValidityChange: onValidityChange
						)
					}
				}
				.padding(.bottom, 12)
			}
		}
		.onChange(of: model.editableThemeTokens) { _, tokens in
			model.currentThemeTokens = tokens
		}
	}

	private func columns(for width: CGFloat) -> [GridItem] {
		width < 250
			? [GridItem(.flexible(), spacing: 16)]
			: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]
	}
}

private struct ThemeColorField: View {
	var descriptor: ThemeColorDescriptor
	@Binding var value: String
	var tokens: ThemeTokens
	var onValidityChange: (String, Bool) -> Void
	@State private var draftValue = ""
	@State private var pickerPresented = false

	var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			Text(descriptor.label)
				.font(.system(size: 10))
				.foregroundStyle(Color(hex: tokens.colorSecondary))
				.lineLimit(1)
			HStack(spacing: 8) {
				Button {
					pickerPresented.toggle()
				} label: {
					Rectangle()
						.fill(Color(hex: normalizedValue))
						.frame(width: 32, height: 32)
				}
				.buttonStyle(.plain)
				.pointerCursor()
				.popover(isPresented: $pickerPresented, arrowEdge: .leading) {
					ThemeHexColorPopover(
						descriptor: descriptor,
						draftValue: $draftValue,
						tokens: tokens
					)
				}
				TextField("#000000", text: $draftValue)
					.textFieldStyle(.plain)
					.font(.system(size: 12))
					.foregroundStyle(Color(hex: tokens.colorPrimary))
					.frame(height: 32)
					.onChange(of: draftValue) { _, newValue in
						applyDraft(newValue)
					}
			}
			.padding(.trailing, 8)
			.frame(height: 32)
			.background(Color(hex: tokens.colorLowest))
			.overlay(
				RoundedRectangle(cornerRadius: 2)
					.stroke(Color(hex: isValidHex(draftValue) ? tokens.colorBorder : "#D64545"), lineWidth: 1)
			)
		}
		.onAppear {
			draftValue = normalizedValue
			onValidityChange(descriptor.id, true)
		}
		.onChange(of: value) { _, newValue in
			let normalized = normalizeHex(newValue) ?? newValue
			if draftValue != normalized {
				draftValue = normalized
			}
			onValidityChange(descriptor.id, isValidHex(normalized))
		}
	}

	private var normalizedValue: String {
		normalizeHex(value) ?? "#000000"
	}

	private func applyDraft(_ draft: String) {
		guard let normalized = normalizeHex(draft) else {
			onValidityChange(descriptor.id, false)
			return
		}
		onValidityChange(descriptor.id, true)
		if value != normalized {
			value = normalized
		}
	}

	private func normalizeHex(_ value: String) -> String? {
		let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
		let pattern = /^#?[0-9A-Fa-f]{6}$/
		guard trimmed.wholeMatch(of: pattern) != nil else {
			return nil
		}
		let withoutHash = trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
		return "#\(withoutHash.uppercased())"
	}

	private func isValidHex(_ value: String) -> Bool {
		normalizeHex(value) != nil
	}
}

private struct ThemeHexColorPopover: View {
	var descriptor: ThemeColorDescriptor
	@Binding var draftValue: String
	var tokens: ThemeTokens
	@FocusState private var fieldFocused: Bool

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text(descriptor.label)
				.font(.system(size: 10, weight: .regular))
				.foregroundStyle(Color(hex: tokens.colorSecondary))
			HStack(spacing: 8) {
				Rectangle()
					.fill(Color(hex: normalizedValue))
					.frame(width: 32, height: 32)
					.overlay(
						Rectangle()
							.stroke(Color(hex: tokens.colorBorder), lineWidth: 1)
					)
				TextField("#000000", text: $draftValue)
					.textFieldStyle(.plain)
					.font(.system(size: 18, weight: .regular).monospaced())
					.foregroundStyle(Color(hex: tokens.colorPrimary))
					.padding(.horizontal, 10)
					.frame(width: 140, height: 36)
					.background(Color(hex: tokens.colorLowest))
					.overlay(
						RoundedRectangle(cornerRadius: 2)
							.stroke(Color(hex: isValidHex(draftValue) ? tokens.colorBorder : "#D64545"), lineWidth: 1)
					)
					.focused($fieldFocused)
			}
			Text(isValidHex(draftValue) ? "HEX" : "Use #RRGGBB")
				.font(.system(size: 10, weight: .regular))
				.foregroundStyle(Color(hex: isValidHex(draftValue) ? tokens.colorSecondary : "#D64545"))
		}
		.padding(10)
		.background(Color(hex: tokens.colorPanel2))
		.onAppear { fieldFocused = true }
	}

	private var normalizedValue: String {
		normalizeHex(draftValue) ?? "#000000"
	}

	private func normalizeHex(_ value: String) -> String? {
		let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
		let pattern = /^#?[0-9A-Fa-f]{6}$/
		guard trimmed.wholeMatch(of: pattern) != nil else {
			return nil
		}
		let withoutHash = trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
		return "#\(withoutHash.uppercased())"
	}

	private func isValidHex(_ value: String) -> Bool {
		normalizeHex(value) != nil
	}
}

private struct ThemeColorDescriptor: Identifiable {
	var id: String
	var label: String
	var keyPath: WritableKeyPath<ThemeTokens, String>

	@MainActor static let all: [ThemeColorDescriptor] = [
		ThemeColorDescriptor(id: "colorPrimary", label: "Primary text", keyPath: \.colorPrimary),
		ThemeColorDescriptor(id: "colorSecondary", label: "Secondary text", keyPath: \.colorSecondary),
		ThemeColorDescriptor(id: "colorButtonText", label: "Button text", keyPath: \.colorButtonText),
		ThemeColorDescriptor(id: "colorButtonFill", label: "Button fill", keyPath: \.colorButtonFill),
		ThemeColorDescriptor(id: "colorButtonFillDark", label: "Button fill dark", keyPath: \.colorButtonFillDark),
		ThemeColorDescriptor(id: "colorLowest", label: "Lowest surface", keyPath: \.colorLowest),
		ThemeColorDescriptor(id: "colorPanel", label: "Panel", keyPath: \.colorPanel),
		ThemeColorDescriptor(id: "colorPanel2", label: "Panel 2", keyPath: \.colorPanel2),
		ThemeColorDescriptor(id: "colorMainSurface", label: "Main surface", keyPath: \.colorMainSurface),
		ThemeColorDescriptor(id: "colorBorder", label: "Border", keyPath: \.colorBorder),
		ThemeColorDescriptor(id: "colorBorderCard", label: "Card border", keyPath: \.colorBorderCard),
		ThemeColorDescriptor(id: "colorTheme", label: "Theme accent", keyPath: \.colorTheme),
		ThemeColorDescriptor(id: "colorCardLink", label: "Card link", keyPath: \.colorCardLink),
		ThemeColorDescriptor(id: "colorCardFill", label: "Card icon fill", keyPath: \.colorCardFill)
	]
}

struct UndoBannerView: View {
	@Bindable var model: AppShellModel
	var banner: UndoBanner

	var body: some View {
		HStack(spacing: 12) {
			Text(banner.message)
				.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
			Button {
				Task { await model.undoLastDelete() }
			} label: {
				Text("Undo")
					.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
			}
			.buttonStyle(.borderless)
			.pointerCursor()
			Button {
				model.undoBanner = nil
			} label: {
				Image(systemName: "xmark")
					.foregroundStyle(Color(hex: model.currentThemeTokens.colorPrimary))
			}
			.buttonStyle(.borderless)
			.pointerCursor()
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 10)
		.background(Color(hex: model.currentThemeTokens.colorPanel2).opacity(0.96), in: RoundedRectangle(cornerRadius: 8))
		.shadow(radius: 8)
		.task(id: banner.id) {
			try? await Task.sleep(nanoseconds: 5_000_000_000)
			if model.undoBanner?.id == banner.id {
				model.undoBanner = nil
			}
		}
	}
}

extension Color {
	init(hex: String) {
		let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
		var value: UInt64 = 0
		Scanner(string: cleaned).scanHexInt64(&value)
		let red = Double((value >> 16) & 0xff) / 255
		let green = Double((value >> 8) & 0xff) / 255
		let blue = Double(value & 0xff) / 255
		self.init(red: red, green: green, blue: blue)
	}

	var hexString: String? {
		let nsColor = NSColor(self)
		guard let color = nsColor.usingColorSpace(.sRGB) else { return nil }
		let red = Int(round(color.redComponent * 255))
		let green = Int(round(color.greenComponent * 255))
		let blue = Int(round(color.blueComponent * 255))
		return String(format: "#%02X%02X%02X", red, green, blue)
	}
}
