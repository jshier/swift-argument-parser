// swift-tools-version:6.1
//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Argument Parser open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
//===----------------------------------------------------------------------===//

import PackageDescription

// The benchmarks are a package of their own, so that the library doesn't
// depend on package-benchmark. Run from this directory:
//
//     swift package --disable-sandbox benchmark
//     swift run -c release launch-probe
//
// package-benchmark itself depends on swift-argument-parser: SwiftPM uses the
// checkout for both, and warns that it does.

let package = Package(
  name: "ArgumentParserBenchmarks",
  platforms: [.macOS(.v15)],
  dependencies: [
    // (package-benchmark's own commands need `DynamicParsing` too.)
    .package(path: "..", traits: ["Macros", "DynamicParsing"]),
    .package(url: "https://github.com/ordo-one/benchmark", from: "1.38.1"),
  ],
  targets: [
    // The commands every executable here parses, and the same ones with
    // `@DirectParsing`, made from them by `Scripts/direct-commands`.
    .target(
      name: "BenchmarkCommands",
      dependencies: [
        .product(name: "ArgumentParser", package: "swift-argument-parser")
      ]),
    .target(
      name: "DirectBenchmarkCommands",
      dependencies: [
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(
          name: "ArgumentParserMacros", package: "swift-argument-parser"),
      ]),
    .executableTarget(
      name: "ParsingBenchmarks",
      dependencies: [
        "BenchmarkCommands",
        "DirectBenchmarkCommands",
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(name: "Benchmark", package: "benchmark"),
      ],
      path: "Benchmarks/ParsingBenchmarks",
      plugins: [.plugin(name: "BenchmarkPlugin", package: "benchmark")]),
    // What the first use in a process costs, which benchmarks that repeat
    // their work can't show.
    .executableTarget(
      name: "launch-probe",
      dependencies: [
        "BenchmarkCommands",
        "DirectBenchmarkCommands",
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
      ]),
    // Everything a set of command lines produces, to compare two versions.
    .executableTarget(
      name: "behavior-dump",
      dependencies: [
        "BenchmarkCommands",
        "DirectBenchmarkCommands",
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
      ]),
  ]
)
