import Foundation

public enum DefaultGroups {
	public static let all: [GroupSeed] = [
		GroupSeed(
			id: "group-ai",
			name: "AI",
			description: "AI tools, models, agents, and research.",
			logic: "Matches AI-related model, agent, and vendor keywords.",
			whitelist: [
				.keyword("gpt"), .keyword("claude"), .keyword("llama"), .keyword("gemini"),
				.keyword("openai"), .keyword("anthropic"), .keyword("perplexity"),
				.keyword("huggingface"), .keyword("ai"), .keyword("agent"),
				.keyword("orchestration"), .keyword("model")
			],
			blacklist: [
				.domain("chatgpt.com"),
				.domain("chat.openai.com"),
				.domain("gemini.google.com"),
				.domain("claude.ai")
			],
			color: "#7048e8",
			isBuiltIn: true,
			isSpecial: false,
			sortOrder: 0
		),
		GroupSeed(
			id: "group-design-webdev",
			name: "Design & Webdev",
			description: "Design systems, UI, UX, CSS, and frontend development.",
			logic: "Matches design and web-development keywords.",
			whitelist: [
				.keyword("css"), .keyword("tailwind"), .keyword("bootstrap"),
				.keyword("design"), .keyword("figma"), .keyword("ui"), .keyword("ux"),
				.keyword("component library"), .keyword("styling"), .keyword("responsive"),
				.keyword("webdev")
			],
			blacklist: [],
			color: "#4263eb",
			isBuiltIn: true,
			isSpecial: false,
			sortOrder: 1
		),
		GroupSeed(
			id: "group-svelte",
			name: "Svelte",
			description: "Svelte and SvelteKit links.",
			logic: "Matches Svelte framework keywords.",
			whitelist: [.keyword("svelte"), .keyword("sveltekit")],
			blacklist: [],
			color: "#fd7e14",
			isBuiltIn: true,
			isSpecial: false,
			sortOrder: 2
		),
		GroupSeed(
			id: "group-youtube",
			name: "YouTube",
			description: "YouTube videos, Shorts, and youtu.be links.",
			logic: "Matches YouTube domains.",
			whitelist: [.domain("youtube.com"), .domain("youtu.be")],
			blacklist: [],
			color: "#f03e3e",
			isBuiltIn: true,
			isSpecial: false,
			sortOrder: 3
		),
		GroupSeed(
			id: "group-github",
			name: "GitHub",
			description: "GitHub repositories, issues, pull requests, and docs.",
			logic: "Matches github.com.",
			whitelist: [.domain("github.com")],
			blacklist: [],
			color: "#ae3ec9",
			isBuiltIn: true,
			isSpecial: false,
			sortOrder: 4
		),
		GroupSeed(
			id: "group-google",
			name: "Google",
			description: "Google properties including Gmail and Drive.",
			logic: "Matches google.com and subdomains.",
			whitelist: [.domain("google.com")],
			blacklist: [],
			color: "#ff6b6b",
			isBuiltIn: true,
			isSpecial: false,
			sortOrder: 5
		),
		GroupSeed(
			id: "group-civitai",
			name: "Civitai",
			description: "Civitai model and image-generation links.",
			logic: "Matches Civitai domains.",
			whitelist: [.domain("civitai.com"), .domain("civitai.red")],
			blacklist: [],
			color: "#15aabf",
			isBuiltIn: true,
			isSpecial: false,
			sortOrder: 6
		),
		GroupSeed(
			id: "group-ai-chat",
			name: "AI Chat",
			description: "AI chat applications and conversational workspaces.",
			logic: "Matches ChatGPT, Gemini, and Claude chat domains.",
			whitelist: [
				.domain("chatgpt.com"),
				.domain("chat.openai.com"),
				.domain("gemini.google.com"),
				.domain("claude.ai"),
				.domain("auth.openai.com"),
				.keyword("chatgpt", target: .title),
				.substring("chatgpt.com", target: .url),
				.substring("auth.openai.com", target: .url)
			],
			blacklist: [],
			color: "#f06595",
			isBuiltIn: true,
			isSpecial: false,
			sortOrder: 7
		),
		GroupSeed(
			id: "group-twitter",
			name: "Twitter",
			description: "Twitter/X posts, profiles, media, and related links.",
			logic: "Matches twitter.com and x.com domains.",
			whitelist: [.domain("twitter.com"), .domain("x.com")],
			blacklist: [],
			color: "#74c0fc",
			isBuiltIn: true,
			isSpecial: false,
			sortOrder: 8
		),
		GroupSeed(
			id: "group-social",
			name: "Social",
			description: "Facebook, Instagram, LinkedIn, and related social-network links.",
			logic: "Matches Facebook, Instagram, and LinkedIn domains.",
			whitelist: [.domain("facebook.com"), .domain("instagram.com"), .domain("linkedin.com")],
			blacklist: [],
			color: "#74c0fc",
			isBuiltIn: true,
			isSpecial: false,
			sortOrder: 9
		),
		GroupSeed(
			id: "group-starred",
			name: "Starred",
			description: "Manually starred links.",
			logic: "Manual membership only.",
			whitelist: [],
			blacklist: [],
			color: "#8FBF28",
			isBuiltIn: true,
			isSpecial: true,
			sortOrder: 10
		),
		GroupSeed(
			id: "group-other",
			name: "Other",
			description: "Fallback group for uncategorized links.",
			logic: "Fallback only when a link has no non-Other group.",
			whitelist: [],
			blacklist: [],
			color: "#f59f00",
			isBuiltIn: true,
			isSpecial: true,
			sortOrder: 11
		)
	]
}

public struct GroupSeed: Equatable, Sendable {
	public var id: String
	public var name: String
	public var description: String
	public var logic: String
	public var whitelist: [GroupRule]
	public var blacklist: [GroupRule]
	public var color: String
	public var isBuiltIn: Bool
	public var isSpecial: Bool
	public var sortOrder: Int
}

public struct GroupRule: Codable, Equatable, Sendable {
	public var kind: RuleKind
	public var value: String
	public var target: RuleTarget

	public init(kind: RuleKind, value: String, target: RuleTarget) {
		self.kind = kind
		self.value = value
		self.target = target
	}

	public static func keyword(_ value: String, target: RuleTarget = .all) -> GroupRule {
		GroupRule(kind: .keyword, value: value, target: target)
	}

	public static func domain(_ value: String, target: RuleTarget = .url) -> GroupRule {
		GroupRule(kind: .domain, value: value, target: target)
	}

	public static func substring(_ value: String, target: RuleTarget = .all) -> GroupRule {
		GroupRule(kind: .substring, value: value, target: target)
	}
}

public enum RuleKind: String, Codable, CaseIterable, Sendable {
	case keyword
	case domain
	case substring
}

public enum RuleTarget: String, Codable, CaseIterable, Sendable {
	case url
	case title
	case description
	case all
}
