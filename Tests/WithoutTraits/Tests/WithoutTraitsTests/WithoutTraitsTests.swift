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

import ArgumentParser
import ArgumentParserMacros
import Testing

private enum Shape: String, CaseIterable, ExpressibleByArgument {
  case circle, square
}

private enum Color: String, EnumerableFlag {
  case red, green
}

/// A value that isn't `Decodable`, and one that is: neither is decoded.
private struct Size: ExpressibleByArgument, Equatable {
  var width: Int
  init?(argument: String) {
    guard let width = Int(argument) else { return nil }
    self.width = width
  }
}

private struct Level: ExpressibleByArgument, Decodable, Equatable {
  var value: Int
  init?(argument: String) {
    guard let value = Int(argument) else { return nil }
    self.value = value
  }
}

@DirectParsing
private struct Draw: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "draw", abstract: "Draws.", version: "1.2",
    subcommands: [Fill.self, Pass.self, Nothing.self])

  @DirectParsing
  struct Depth: ParsableArguments {
    @Option(help: "How deep.") var depth: Int
    @Flag var force = false
    func validate() throws {
      if depth > 9 { throw ValidationError("Too deep.") }
    }
  }

  @DirectParsing
  struct Shared: ParsableArguments {
    @OptionGroup var depth: Depth
    @Option var name = "shared"
  }

  @DirectParsing
  struct Fill: ParsableCommand {
    @OptionGroup var shared: Shared
    @ParentCommand var parent: Draw
    @Argument var value: String
  }

  @DirectParsing
  struct Pass: ParsableCommand {
    @Argument(parsing: .captureForPassthrough) var rest: [String] = []
  }

  @DirectParsing
  struct Nothing: ParsableCommand {}

  @OptionGroup var shared: Shared
  @Option(name: .shortAndLong, help: "The shape.") var shape = Shape.circle
  @Option(transform: { $0.count }) var length = 0
  @Option var define: [String] = []
  @Option var size: Size?
  @Option var level: Level?
  @Flag var color = Color.red
  @Flag(inversion: .prefixedNo) var cache = true
  @Flag(name: .shortAndLong) var verbose: Int
  var unparsed = 7
}

@DirectParsing
private struct Later: AsyncParsableCommand {
  @Argument var number: Int
  func run() async throws { if number == 0 { throw ExitCode(4) } }
}

/// The library without the `DynamicParsing`, `Codable`, and `Foundation`
/// traits.
@Suite struct WithoutTraitsTests {
  private func message(_ arguments: [String]) -> String {
    do {
      var command = try Draw.parseAsRoot(arguments)
      try command.run()
      return "parsed"
    } catch {
      return
        "\(Draw.exitCode(for: error).rawValue) \(Draw.fullMessage(for: error, columns: 80))"
    }
  }

  /// Which also says that a dependency hasn't enabled them for everybody.
  @Test func nothingIsDecodable() {
    #expect(!(Draw.self is any Decodable.Type))
    #expect(!(Draw.Shared.self is any Decodable.Type))
    #expect(!(Option<Int>.self is any Decodable.Type))
    #expect(!(OptionGroup<Draw.Shared>.self is any Decodable.Type))
  }

  @Test func valuesAndDefaults() throws {
    let plain = try Draw.parse(["--depth", "1"])
    #expect(plain.shared.depth.depth == 1)
    #expect(!plain.shared.depth.force)
    #expect(plain.shared.name == "shared")
    #expect(plain.shape == .circle)
    #expect(plain.length == 0)
    #expect(plain.define.isEmpty)
    #expect(plain.size == nil)
    #expect(plain.level == nil)
    #expect(plain.color == .red)
    #expect(plain.cache)
    #expect(plain.verbose == 0)
    #expect(plain.unparsed == 7)

    let full = try Draw.parse([
      "--depth=2", "--force", "--name", "n", "-s", "square", "--length",
      "four", "--define", "a", "--define=b", "--size", "3", "--level", "4",
      "--green", "--no-cache", "-vv", "--verbose",
    ])
    #expect(full.shared.depth.depth == 2)
    #expect(full.shared.depth.force)
    #expect(full.shared.name == "n")
    #expect(full.shape == .square)
    #expect(full.length == 4)
    #expect(full.define == ["a", "b"])
    #expect(full.size?.width == 3)
    #expect(full.level?.value == 4)
    #expect(full.color == .green)
    #expect(!full.cache)
    #expect(full.verbose == 3)
  }

  @Test func subcommands() throws {
    let fill = try #require(
      try Draw.parseAsRoot(
        ["--depth", "1", "--shape", "square", "fill", "value", "--force"])
        as? Draw.Fill)
    #expect(fill.value == "value")
    #expect(fill.parent.shape == .square)
    #expect(fill.shared.depth.depth == 1)
    let pass = try #require(
      try Draw.parseAsRoot(["--depth", "1", "pass", "--any", "-x"])
        as? Draw.Pass)
    #expect(pass.rest == ["--any", "-x"])
    #expect(
      try Draw.parseAsRoot(["--depth", "1", "nothing"]) is Draw.Nothing)
  }

  @Test func optionGroupsParseOnTheirOwn() throws {
    let shared = try Draw.Shared.parse(["--depth", "4", "--name", "n"])
    #expect(shared.depth.depth == 4)
    #expect(shared.name == "n")
    #expect(
      Draw.Shared.helpMessage(columns: 80).contains("--depth <depth>"))
  }

  @Test(arguments: [
    (
      ["--depth", "x"],
      "64 Error: The value 'x' is invalid for '--depth <depth>'"
    ),
    (["--depth"], "64 Error: Missing value for '--depth <depth>'"),
    (["--depth", "10"], "64 Error: Too deep."),
    ([], "64 Error: Missing expected argument '--depth <depth>'"),
    (
      ["--depth", "1", "--nmae", "x"],
      "64 Error: Unknown option '--nmae'. Did you mean '--name'?"
    ),
    (
      ["--depth", "1", "-s", "oval"],
      "64 Error: The value 'oval' is invalid for '-s <shape>'. Please provide one of 'circle' and 'square'."
    ),
    (["--depth", "1", "extra"], "64 Error: Unexpected argument 'extra'"),
    (
      ["--depth", "1", "fill"], "64 Error: Missing expected argument '<value>'"
    ),
    (["--version"], "0 1.2"),
  ])
  func messages(arguments: [String], expected: String) {
    #expect(message(arguments).hasPrefix(expected))
  }

  @Test func help() {
    #expect(
      message(["--help"]) == """
        0 OVERVIEW: Draws.

        USAGE: draw [<options>] --depth <depth> <subcommand>

        OPTIONS:
          --depth <depth>         How deep.
          --force
          --name <name>           (default: shared)
          -s, --shape <shape>     The shape. (values: circle, square; default: circle)
          --length <length>
          --define <define>
          --size <size>
          --level <level>
          --red/--green           (default: --red)
          --cache/--no-cache      (default: --cache)
          -v, --verbose
          --version               Show the version.
          -h, --help              Show help information.

        SUBCOMMANDS:
          fill
          pass
          nothing

          See 'draw help <subcommand>' for detailed help.
        """)
  }

  @Test func helpOfSubcommands() {
    let help = message(["--depth", "1", "fill", "--help"])
    #expect(
      help.hasPrefix(
        "0 USAGE: draw fill --depth <depth> [--force] [--name <name>] <value>\n"
      ))
    #expect(help.contains("\nARGUMENTS:\n  <value>\n"))
  }

  @Test(arguments: [CompletionShell.zsh, .bash, .fish])
  func completionScripts(shell: CompletionShell) {
    let script = Draw.completionScript(for: shell)
    #expect(script.contains("shape"))
    #expect(script.contains("square"))
  }

  /// The JSON is written without the types' `Encodable` conformances, which
  /// aren't there.
  @Test func helpDump() {
    let dump = message(["--experimental-dump-help"])
    #expect(dump.contains(#""serializationVersion" : 0"#))
    #expect(dump.contains(#""commandName" : "fill""#))
  }

  @Test func asynchronousCommands() async throws {
    let command = try Later.parse(["3"])
    #expect(command.number == 3)
    try await command.run()
    let error = await #expect(throws: ExitCode.self) {
      try await Later.parse(["0"]).run()
    }
    #expect(Later.exitCode(for: try #require(error)).rawValue == 4)
  }
}
