import Foundation
import FractalLensCore

enum AppTab: Hashable, Identifiable, Codable {
	case history
	case time
	case group(String)

	var id: String {
		switch self {
		case .history: "history"
		case .time: "time"
		case .group(let id): "group:\(id)"
		}
	}

	var title: String {
		switch self {
		case .history: "History"
		case .time: "Time View"
		case .group(let id): id
		}
	}

	static func from(id: String) -> AppTab {
		if id == "history" { return .history }
		if id == "time" { return .time }
		if id.hasPrefix("group:") {
			return .group(String(id.dropFirst("group:".count)))
		}
		return .history
	}
}

enum ViewMode: String, Codable, CaseIterable, Identifiable {
	case list
	case grid

	var id: String { rawValue }
}

enum SortOption: String, CaseIterable, Identifiable, Codable {
	case mostRecent = "Most Recent"
	case oldest = "Oldest"
	case titleAZ = "Title A-Z"
	case titleZA = "Title Z-A"
	case mostVisited = "Most Visited"

	var id: String { rawValue }
}

enum ModalRoute: Identifiable {
	case addLink
	case editLink(LinkListItem)
	case createGroup
	case editGroup(SidebarGroupItem)

	var id: String {
		switch self {
		case .addLink: "addLink"
		case .editLink(let link): "editLink:\(link.id)"
		case .createGroup: "createGroup"
		case .editGroup(let group): "editGroup:\(group.id)"
		}
	}
}

struct SyncLogEntry: Identifiable, Equatable {
	var id = UUID()
	var timestamp = Date()
	var message: String
}

struct SyncProgressState: Equatable {
	var title = "Ready"
	var detail = "Select browsers and start sync."
	var fraction = 0.0
	var isActive = false
}

struct UndoBanner: Identifiable, Equatable {
	enum Kind: Equatable {
		case link(LinkListItem)
		case group(SidebarGroupItem)
	}

	var id = UUID()
	var message: String
	var kind: Kind
}

struct ToastMessage: Identifiable, Equatable {
	enum Kind: Equatable {
		case info
		case success
		case error
	}

	var id = UUID()
	var message: String
	var kind: Kind
}
