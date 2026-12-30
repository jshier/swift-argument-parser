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

import ArgumentParser
import Benchmark
import BenchmarkCommands
import DirectBenchmarkCommands

// The benchmark tool launches this executable once to list the benchmarks and
// again for each one it runs, so registration does no work beyond making the
// closures.
let benchmarks: @Sendable () -> Void = {
  Benchmark.defaultConfiguration = .init(
    metrics: [
      .wallClock, .instructions, .mallocCountTotal, .retainCount,
      .releaseCount,
    ],
    warmupIterations: 10,
    scalingFactor: .one,
    maxDuration: .seconds(2),
    maxIterations: 500)

  func parse(
    _ name: String, _ command: any ParsableCommand.Type,
    _ arguments: @escaping @Sendable () -> [String],
    configuration: Benchmark.Configuration = Benchmark.defaultConfiguration
  ) {
    Benchmark(name, configuration: configuration) { benchmark in
      let arguments = arguments()
      _ = try command.parseAsRoot(arguments)
      benchmark.startMeasurement()
      for _ in benchmark.scaledIterations {
        blackHole(try command.parseAsRoot(arguments))
      }
      benchmark.stopMeasurement()
    }
  }

  parse("Parse-tiny", Tiny.self, { Tiny.arguments })
  parse("Parse-wide", Wide.self, { Wide.arguments })
  parse("Parse-wide-one-argument", Wide.self, { Wide.oneArgument })
  parse("Parse-tree", Tree.self, { Tree.arguments })
  parse("Parse-tree-nested", Tree.self, { Tree.nestedArguments })
  parse("Parse-tree-passthrough", Tree.self, { Tree.passthroughArguments })

  // The same commands with `@DirectParsing`.
  parse("Direct-parse-tiny", Direct.Tiny.self, { Tiny.arguments })
  parse("Direct-parse-wide", Direct.Wide.self, { Wide.arguments })
  parse("Direct-parse-tree", Direct.Tree.self, { Tree.arguments })
  parse("Direct-parse-tree-nested", Direct.Tree.self, { Tree.nestedArguments })
  parse(
    "Direct-parse-tree-passthrough", Direct.Tree.self,
    { Tree.passthroughArguments })

  parse(
    "Direct-parse-options-1000", Direct.Files.self,
    { Files.optionArguments(1000) })

  // The same work an input, whatever the count: these show what grows faster.
  for count in [100, 1000, 10_000] {
    var configuration = Benchmark.defaultConfiguration
    configuration.maxIterations = count == 10_000 ? 5 : 50
    configuration.warmupIterations = 1
    parse(
      "Parse-files-\(count)", Files.self, { Files.fileArguments(count) },
      configuration: configuration)
    parse(
      "Parse-options-\(count)", Files.self, { Files.optionArguments(count) },
      configuration: configuration)
  }

  Benchmark("Help-wide") { benchmark in
    for _ in benchmark.scaledIterations {
      blackHole(Wide.helpMessage(columns: 80))
    }
  }
  Benchmark("Help-tree-test") { benchmark in
    for _ in benchmark.scaledIterations {
      blackHole(Tree.helpMessage(for: Test.self, columns: 80))
    }
  }
  Benchmark("Usage-wide") { benchmark in
    for _ in benchmark.scaledIterations {
      blackHole(Wide.usageString())
    }
  }
  // A refused command line, through to what the user reads.
  Benchmark("Error-wide-unknown-option") { benchmark in
    for _ in benchmark.scaledIterations {
      do {
        _ = try Wide.parseAsRoot(Wide.unknownOption)
      } catch {
        blackHole(Wide.fullMessage(for: error, columns: 80))
      }
    }
  }
  for shell in [CompletionShell.zsh, .bash, .fish] {
    Benchmark("Completions-tree-\(shell.rawValue)") { benchmark in
      for _ in benchmark.scaledIterations {
        blackHole(Tree.completionScript(for: shell))
      }
    }
  }
}
