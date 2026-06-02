// swift-tools-version: 6.2

import PackageDescription

let package = Package(
	name: "FractalLens",
	platforms: [
		.macOS(.v26)
	],
	products: [
		.executable(name: "FractalLens", targets: ["FractalLens"]),
		.library(name: "FractalLensCore", targets: ["FractalLensCore"])
	],
	dependencies: [
		.package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0"),
		.package(url: "https://github.com/scinfu/SwiftSoup.git", from: "2.6.0"),
		.package(url: "https://github.com/jaredhowland/html-to-markdown-swift.git", from: "0.9.0"),
		.package(url: "https://github.com/jpsim/Yams.git", from: "5.1.3")
	],
	targets: [
		.executableTarget(
			name: "FractalLens",
			dependencies: ["FractalLensCore"],
			resources: [
				.copy("Resources")
			]
		),
		.target(
			name: "FractalLensCore",
			dependencies: [
				.product(name: "GRDB", package: "GRDB.swift"),
				.product(name: "SwiftSoup", package: "SwiftSoup"),
				.product(name: "HTMLToMarkdown", package: "html-to-markdown-swift"),
				.product(name: "Yams", package: "Yams")
			]
		),
		.testTarget(
			name: "FractalLensCoreTests",
			dependencies: ["FractalLensCore"]
		)
	]
)
