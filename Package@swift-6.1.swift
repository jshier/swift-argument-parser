// swift-tools-version:6.1
//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Argument Parser open source project
//
// Copyright (c) 2020 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
//===----------------------------------------------------------------------===//

import CompilerPluginSupport
import PackageDescription

// This manifest adds the package's traits, which need Swift 6.1, to what
// `Package.swift` declares. Change both.

/// A condition for what only the `Macros` trait needs.
///
/// Without the trait, nobody who depends on this
/// package fetches swift-syntax.
let withMacros = TargetDependencyCondition.when(traits: ["Macros"])

var package = Package(
  name: "swift-argument-parser",
  products: [
    .library(
      name: "ArgumentParser",
      targets: ["ArgumentParser"]),
    .library(
      name: "ArgumentParserMacros",
      targets: ["ArgumentParserMacros"]),
    .plugin(
      name: "GenerateDoccReference",
      targets: ["GenerateDoccReference"]),
    .plugin(
      name: "GenerateManual",
      targets: ["GenerateManual"]),
  ],
  traits: [
    // None is enabled by default: SwiftPM builds this package once for
    // everybody in a graph, with every trait that any of them asks for, and
    // everybody who doesn't say gets the defaults.
    .trait(
      name: "DynamicParsing",
      description: """
        Parse types without the `DirectParsing` macro, by reflecting and \
        decoding them. This package's own examples, tools, plugins, and tests \
        need it.
        """,
      enabledTraits: ["Codable"]),
    .trait(
      name: "Codable",
      description: """
        Conform parsable types and their properties to `Decodable`, and \
        `ArgumentParserToolInfo`'s types to `Codable`.
        """),
    .trait(
      name: "Foundation",
      description: """
        Describe errors with `LocalizedError` and `NSError`. Without this \
        trait, the library doesn't import Foundation.
        """),
    .trait(
      name: "Macros",
      description: "Builds `ArgumentParserMacros`, which needs swift-syntax."),
    .trait(
      name: "MacroTests",
      description: "Tests the macros, which needs swift-macro-testing.",
      enabledTraits: ["Macros", "DynamicParsing"]),
  ],
  dependencies: [
    .package(
      url: "https://github.com/swiftlang/swift-syntax",
      "600.0.0"..<"605.0.0"),
    .package(
      url: "https://github.com/pointfreeco/swift-macro-testing",
      from: "0.6.5"),
  ],
  targets: [
    // Core Library
    .target(
      name: "ArgumentParser",
      dependencies: ["ArgumentParserToolInfo"],
      exclude: ["CMakeLists.txt"]),
    .target(
      name: "ArgumentParserTestHelpers",
      dependencies: ["ArgumentParser", "ArgumentParserToolInfo"],
      exclude: ["CMakeLists.txt"]),
    .target(
      name: "ArgumentParserToolInfo",
      exclude: ["CMakeLists.txt"]),

    // Macros
    .target(
      name: "ArgumentParserMacros",
      dependencies: ["ArgumentParser", "ArgumentParserMacrosPlugin"]),
    .macro(
      name: "ArgumentParserMacrosPlugin",
      dependencies: [
        .product(
          name: "SwiftCompilerPlugin", package: "swift-syntax",
          condition: withMacros),
        .product(
          name: "SwiftDiagnostics", package: "swift-syntax",
          condition: withMacros),
        .product(
          name: "SwiftSyntax", package: "swift-syntax", condition: withMacros),
        .product(
          name: "SwiftSyntaxBuilder", package: "swift-syntax",
          condition: withMacros),
        .product(
          name: "SwiftSyntaxMacros", package: "swift-syntax",
          condition: withMacros),
      ]),

    // Plugins
    .plugin(
      name: "GenerateDoccReference",
      capability: .command(
        intent: .custom(
          verb: "generate-docc-reference",
          description:
            "Generate a documentation reference for a specified target."),
        permissions: [
          .writeToPackageDirectory(
            reason: "This command generates documentation.")
        ]),
      dependencies: ["generate-docc-reference"]),
    .plugin(
      name: "GenerateManual",
      capability: .command(
        intent: .custom(
          verb: "generate-manual",
          description: "Generate a manual entry for a specified target.")),
      dependencies: ["generate-manual"]),

    // Examples
    .executableTarget(
      name: "roll",
      dependencies: ["ArgumentParser"],
      path: "Examples/roll"),
    .executableTarget(
      name: "math",
      dependencies: ["ArgumentParser"],
      path: "Examples/math"),
    .executableTarget(
      name: "repeat",
      dependencies: ["ArgumentParser"],
      path: "Examples/repeat"),
    .executableTarget(
      name: "color",
      dependencies: ["ArgumentParser"],
      path: "Examples/color"),
    .executableTarget(
      name: "default-as-flag",
      dependencies: ["ArgumentParser"],
      path: "Examples/default-as-flag"
    ),

    // Tools
    .executableTarget(
      name: "generate-docc-reference",
      dependencies: ["ArgumentParser", "ArgumentParserToolInfo"],
      path: "Tools/generate-docc-reference"),
    .executableTarget(
      name: "generate-manual",
      dependencies: ["ArgumentParser", "ArgumentParserToolInfo"],
      path: "Tools/generate-manual"),

    // Tests
    .testTarget(
      name: "ArgumentParserDirectParsingTests",
      dependencies: ["ArgumentParser", "ArgumentParserMacros"]),
    .testTarget(
      name: "ArgumentParserEndToEndTests",
      dependencies: ["ArgumentParser", "ArgumentParserTestHelpers"],
      exclude: ["CMakeLists.txt"]),
    .testTarget(
      name: "ArgumentParserExampleTests",
      dependencies: ["ArgumentParserTestHelpers"],
      exclude: ["Snapshots"],
      resources: [.copy("CountLinesTest.txt")]),
    .testTarget(
      name: "ArgumentParserGenerateDoccReferenceTests",
      dependencies: ["ArgumentParserTestHelpers"],
      exclude: ["Snapshots"]),
    .testTarget(
      name: "ArgumentParserGenerateManualTests",
      dependencies: ["ArgumentParserTestHelpers"],
      exclude: ["Snapshots"]),
    .testTarget(
      name: "ArgumentParserMacrosTests",
      dependencies: ["ArgumentParserMacros", "ArgumentParserTestHelpers"]),
    .testTarget(
      name: "ArgumentParserMacrosPluginTests",
      dependencies: [
        "ArgumentParserMacrosPlugin",
        .product(
          name: "MacroTesting", package: "swift-macro-testing",
          condition: .when(traits: ["MacroTests"])),
      ]),
    .testTarget(
      name: "ArgumentParserPackageManagerTests",
      dependencies: ["ArgumentParser", "ArgumentParserTestHelpers"],
      exclude: ["CMakeLists.txt"]),
    .testTarget(
      name: "ArgumentParserToolInfoTests",
      dependencies: ["ArgumentParserToolInfo"],
      exclude: ["Examples"]),
    .testTarget(
      name: "ArgumentParserUnitTests",
      dependencies: ["ArgumentParser", "ArgumentParserTestHelpers"],
      exclude: ["CMakeLists.txt", "Snapshots"]),
  ]
)

#if os(macOS)
package.targets.append(contentsOf: [
  // Examples
  .executableTarget(
    name: "count-lines",
    dependencies: ["ArgumentParser"],
    path: "Examples/count-lines"),

  // Tools
  .executableTarget(
    name: "changelog-authors",
    dependencies: ["ArgumentParser"],
    path: "Tools/changelog-authors"),
])
#endif
