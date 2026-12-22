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
import BenchmarkCommands
import DirectBenchmarkCommands

// Prints everything the library produces for a fixed set of command lines,
// some written by hand and many made from a seed. Two versions behave alike if
// their output is the same:
//
//     behavior-dump [COUNT] > new.txt; diff old.txt new.txt
//
// With `--direct`, the commands that have a copy with `@DirectParsing` are
// replaced by it, which must not show either.

struct SplitMix64: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}

func show(_ command: any ParsableCommand.Type, _ arguments: [String]) {
  print("$ \(command) \(arguments)")
  do {
    print(try command.parseAsRoot(arguments))
  } catch {
    print(
      command.exitCode(for: error).rawValue,
      command.message(for: error),
      command.fullMessage(for: error, columns: 80), separator: "\n")
  }
}

let count = CommandLine.arguments.dropFirst().first.flatMap { Int($0) } ?? 4000
let isDirect = CommandLine.arguments.contains("--direct")

typealias Vocabulary = (command: any ParsableCommand.Type, words: [String])
let common = [
  "--help", "-h", "--version", "--help-hidden", "--", "-", "", "x", "3",
  "--nope", "-z", "--=", "---x", "help", "a=b", "é", "-é", "--é=ü",
  "--experimental-dump-help", "--generate-completion-script",
]
let vocabularies: [Vocabulary] = [
  (
    isDirect ? Direct.Tiny.self : Tiny.self,
    ["--name", "--name=", "--name=y", "--loud", "--loud=1", "-name"]
  ),
  (
    isDirect ? Direct.Wide.self : Wide.self,
    [
      "a.zip", "-d", "-dv", "-vld", "-d=out", "--directory", "--dirctory",
      "--decode-threads", "8", "--decode-threads=q", "-v", "--verbose",
      "--disk-compression", "none", "--disk-compression=zip", "-o", "--input",
      "map",
    ]
  ),
  (
    isDirect ? Direct.Tree.self : Tree.self,
    [
      "test", "build", "b", "run", "package", "update", "resolve", "clean",
      "-c", "release", "--jobs", "8", "-vv", "-v", "--filter", "--no-color",
      "--color", "--quiet", "--debug", "--swiftc", "--linker=-x", "-n",
      "--package-path", "/tmp", "--version", "5", "tool",
    ]
  ),
  (
    isDirect ? Direct.Files.self : Files.self,
    ["-r", "-rd", "-d", "K=V", "--define=K", "--recursive", "a", "b", "c"]
  ),
  (
    Shapes.self,
    [
      "-Dx", "-D", "-d", "--def", "--def=q", "-std", "-std=c", "--up-to", "4",
      "5", "--anything", "--scanning", "--scanning=9", "--hex", "ff",
      "--hex=zz",
      "--color", "--color=red", "--shape", "square", "--shape=oval", "--secret",
      "--red", "--green", "--blue", "-b", "--enable-cache", "--disable-cache",
      "--index", "--no-index", "-l", "-ll", "-lb", "--level", "1", "2", "-?",
      "--own=2", "--up-to=4",
    ]
  ),
  (
    Parent.self,
    [
      "unrecognized", "un", "remaining", "child", "--depth", "1", "--depth=2",
      "--depth=11", "-f", "--force", "--name", "n", "--trick=5", "--rest",
      "--rest=1", "-v", "--verbose", "value",
    ]
  ),
]

for (command, words) in vocabularies {
  for columns in [40, 80, 200] {
    print(command.helpMessage(columns: columns))
    print(command.helpMessage(includeHidden: true, columns: columns))
  }
  print(command.usageString(), command.usageString(includeHidden: true))
  // Its sets are printed in no particular order.
  print(command._dumpHelp().count)
  for shell in CompletionShell.allCases {
    print(command.completionScript(for: shell))
  }
  show(command, [])
  for word in words + common { show(command, [word]) }

  var generator = SplitMix64(state: 42)
  for _ in 0..<count {
    let length = Int.random(in: 1...8, using: &generator)
    var line: [String] = []
    for _ in 0..<length {
      let useCommon = Int.random(in: 0..<8, using: &generator) == 0
      // swift-format-ignore: NeverForceUnwrap
      // Neither list is empty.
      line.append(
        (useCommon ? common : words).randomElement(using: &generator)!)
    }
    // Most lines need these to get further than a missing value.
    if command == Shapes.self, Bool.random(using: &generator) {
      line = ["--enable-cache", "7"] + line
    }
    if command == Parent.self, Bool.random(using: &generator) {
      line = ["--depth", "1"] + line
    }
    show(command, line)
  }
}
let tree: any ParsableCommand.Type = isDirect ? Direct.Tree.self : Tree.self
let update: any ParsableCommand.Type =
  isDirect ? Direct.Update.self : Update.self
for subcommand in tree.configuration.subcommands + [update] {
  print(tree.helpMessage(for: subcommand, columns: 80))
  print(tree.usageString(for: subcommand))
}
for subcommand in Parent.configuration.subcommands {
  print(Parent.helpMessage(for: subcommand, includeHidden: true, columns: 80))
}
let files: any ParsableCommand.Type = isDirect ? Direct.Files.self : Files.self
for count in [50, 300] {
  show(files, Files.fileArguments(count) + Files.optionArguments(count))
  show(files, Files.fileArguments(count) + ["--", "--define", "-r"])
}
