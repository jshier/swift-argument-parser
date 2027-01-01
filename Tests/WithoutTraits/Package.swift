// swift-tools-version:6.1
//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Argument Parser open source project
//
// Copyright (c) 2027 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
//===----------------------------------------------------------------------===//

import PackageDescription

// Tests of the library as it's built for who asks for no trait but the
// macro's: without reflection, `Decodable`, and Foundation. They're a package
// of their own because the examples, tools, and other tests don't compile
// without the `DynamicParsing` trait, and SwiftPM builds all of a package's
// own targets. Run from the repository's root:
//
//     swift test --package-path Tests/WithoutTraits

let package = Package(
  name: "WithoutTraits",
  platforms: [.macOS(.v13)],
  dependencies: [
    .package(name: "swift-argument-parser", path: "../..", traits: ["Macros"])
  ],
  targets: [
    .testTarget(
      name: "WithoutTraitsTests",
      dependencies: [
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(
          name: "ArgumentParserMacros", package: "swift-argument-parser"),
      ])
  ]
)
