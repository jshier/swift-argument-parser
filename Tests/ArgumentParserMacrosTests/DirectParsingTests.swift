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

#if Macros
import ArgumentParser
import ArgumentParserMacros
import Foundation
import Testing

// The same commands with and without the macro.

private enum Shape: String, CaseIterable, ExpressibleByArgument {
  case circle, square
}

private enum Color: String, EnumerableFlag {
  case red, green
}

private typealias Setting = Option

/// A wrapper that has nothing to do with parsing.
@propertyWrapper
private struct Clamped: Decodable {
  var wrappedValue: Int
  init(wrappedValue: Int) { self.wrappedValue = min(wrappedValue, 10) }
}

private struct Reflected: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "command", version: "1",
    subcommands: [Child.self, Passthrough.self])

  struct Inner: ParsableArguments {
    @Option(help: "How deep.") var depth: Int
    @Flag var force = false
    func validate() throws {
      if depth > 9 { throw ValidationError("Too deep.") }
    }
  }

  struct Outer: ParsableArguments {
    @OptionGroup(title: "Inner") var inner: Inner
    @Option var name = "outer"
  }

  struct Child: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "child")
    @OptionGroup var outer: Outer
    @ParentCommand var parent: Reflected
    @Argument var value: String
  }

  struct Passthrough: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "pass")
    @Argument(parsing: .captureForPassthrough) var rest: [String] = []
  }

  @OptionGroup var outer: Outer
  @Option(name: .shortAndLong, help: "The shape.") var shape = Shape.circle
  @Option(defaultAsFlag: "auto") var tint: String?
  @Option(transform: { $0.count }) var length = 0
  @Option var define: [String] = []
  @Flag var color = Color.red
  @Flag(inversion: .prefixedNo) var cache = true
  @Flag(name: .shortAndLong) var verbose: Int
  @Flag var `default` = false
  var unparsed = 7
  @Clamped var clamped = 11
  @Setting(help: "An alias of an option.") var setting = "a"
  #if DEBUG || !DEBUG
  @Flag var conditional = false
  #endif
}

@DirectParsing
private struct Direct: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "command", version: "1",
    subcommands: [Child.self, Passthrough.self])

  @DirectParsing
  struct Inner: ParsableArguments {
    @Option(help: "How deep.") var depth: Int
    @Flag var force = false
    func validate() throws {
      if depth > 9 { throw ValidationError("Too deep.") }
    }
  }

  @DirectParsing
  struct Outer: ParsableArguments {
    @OptionGroup(title: "Inner") var inner: Inner
    @Option var name = "outer"
  }

  @DirectParsing
  struct Child: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "child")
    @OptionGroup var outer: Outer
    @ParentCommand var parent: Direct
    @Argument var value: String
  }

  @DirectParsing
  struct Passthrough: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "pass")
    @Argument(parsing: .captureForPassthrough) var rest: [String] = []
  }

  @OptionGroup var outer: Outer
  @Option(name: .shortAndLong, help: "The shape.") var shape = Shape.circle
  @Option(defaultAsFlag: "auto") var tint: String?
  @Option(transform: { $0.count }) var length = 0
  @Option var define: [String] = []
  @Flag var color = Color.red
  @Flag(inversion: .prefixedNo) var cache = true
  @Flag(name: .shortAndLong) var verbose: Int
  @Flag var `default` = false
  var unparsed = 7
  @Clamped var clamped = 11
  @Setting(help: "An alias of an option.") var setting = "a"
  #if DEBUG || !DEBUG
  @Flag var conditional = false
  #endif
}

/// A direct command whose option group is reflected, and the reverse.
@DirectParsing
private struct DirectWithReflectedGroup: ParsableCommand {
  static let configuration = CommandConfiguration(commandName: "mixed")
  @OptionGroup var outer: Reflected.Outer
  @Flag var last = false
}

private struct ReflectedWithDirectGroup: ParsableCommand {
  static let configuration = CommandConfiguration(commandName: "mixed")
  @OptionGroup var outer: Direct.Outer
  @Flag var last = false
}

@Suite struct DirectParsingTests {
  /// What parsing gives, or the message and exit code of what it throws, with
  /// the names of the direct types replaced by those of the reflected ones.
  private func outcome(
    _ command: any ParsableCommand.Type, _ arguments: [String]
  ) -> String {
    do {
      var parsed = try command.parseAsRoot(arguments)
      // A request for help is a command that throws the text to show.
      if "\(type(of: parsed))" == "HelpCommand" { try parsed.run() }
      return "\(parsed)"
        .replacingOccurrences(of: "Direct", with: "Reflected")
    } catch {
      let message = command.fullMessage(for: error, columns: 80)
      return "\(command.exitCode(for: error).rawValue) \(message)"
    }
  }

  private static let commandLines: [[String]] = [
    [],
    ["--depth", "1"],
    ["--depth", "10"],
    ["--depth", "x"],
    ["--depth"],
    ["--depth", "1", "--shape", "square", "--define", "a", "--define=b"],
    ["--depth", "1", "-s", "oval"],
    ["--depth", "1", "--tint"],
    ["--depth", "1", "--tint", "blue", "--length", "word"],
    ["--depth", "1", "--green", "--no-cache", "-vv", "--verbose"],
    ["--depth", "1", "--red", "--green"],
    ["--depth", "1", "--default", "--conditional", "--force"],
    ["--depth", "1", "--unparsed", "8"],
    ["--depth", "1", "--clamped", "8"],
    ["--depth", "1", "--setting", "b"],
    ["--depth", "1", "--nmae", "x"],
    ["--depth", "1", "child", "value"],
    ["--depth", "1", "--name", "n", "child"],
    ["--depth", "1", "--shape", "square", "child", "value", "--force"],
    ["--depth", "1", "pass", "--anything", "goes", "-x"],
    ["--depth", "1", "extra"],
    ["--help"],
    ["--version"],
    ["help", "child"],
    ["child", "--help"],
  ]

  @Test(arguments: commandLines)
  func parsesAsReflectedDoes(arguments: [String]) {
    #expect(
      outcome(Direct.self, arguments) == outcome(Reflected.self, arguments))
  }

  @Test(
    arguments: [
      [], ["--depth", "1"], ["--depth", "10"], ["--depth", "2", "--last"],
      ["--name", "x", "--depth", "3", "--force"], ["--help"],
    ])
  func groupsCanBeMixed(arguments: [String]) {
    #expect(
      outcome(DirectWithReflectedGroup.self, arguments)
        == outcome(ReflectedWithDirectGroup.self, arguments))
  }

  @Test func helpIsTheSame() {
    for includeHidden in [false, true] {
      #expect(
        Direct.helpMessage(includeHidden: includeHidden, columns: 80)
          == Reflected.helpMessage(includeHidden: includeHidden, columns: 80))
    }
    #expect(Direct.usageString() == Reflected.usageString())
    #expect(
      Direct.completionScript(for: .zsh)
        == Reflected.completionScript(for: .zsh)
    )
  }

  @Test func optionGroupsParseOnTheirOwn() throws {
    let options = try Direct.Outer.parse(["--depth", "4", "--name", "n"])
    #expect(options.inner.depth == 4)
    #expect(options.name == "n")
  }

  @Test func parentIsTheParsedOne() throws {
    let child = try #require(
      try Direct.parseAsRoot([
        "--depth", "1", "--shape", "square", "child", "value",
      ]) as? Direct.Child)
    #expect(child.parent.shape == .square)
    #expect(child.outer.inner.depth == 1)
    #expect(child.value == "value")
  }
}
#endif
