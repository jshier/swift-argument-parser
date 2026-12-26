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
import Testing

// `Reflected` and `Direct` declare the same commands, without and with the
// macro. Whatever a command line does with one, it has to do with the other.

enum Color: String, CaseIterable, ExpressibleByArgument {
  case red, green
}

enum Level: Int, EnumerableFlag {
  case low, high

  static func name(for value: Level) -> NameSpecification {
    value == .low ? .shortAndLong : .long
  }
}

let prefix = "computed"

enum Reflected {
  struct Shared: ParsableArguments {
    @Flag(name: .shortAndLong, help: "Say more.") var verbose: Int
    @Option(help: "A color.") var color = Color.red

    func validate() throws {
      if verbose > 3 { throw ValidationError("Too verbose.") }
    }
  }

  struct Nested: ParsableArguments {
    @OptionGroup var shared: Shared
    @Option(name: .customLong(prefix + "-name")) var computed: String?
  }

  struct Root: ParsableCommand {
    static let configuration = CommandConfiguration(
      commandName: "root", version: "1.2.3",
      subcommands: [Copy.self, Pass.self, Rest.self],
      defaultSubcommand: Copy.self
    )
    @Flag var rootFlag = false
  }

  struct Copy: ParsableCommand {
    static let configuration = CommandConfiguration(
      commandName: "copy", aliases: ["cp"])
    @ParentCommand var root: Root
    @OptionGroup(title: "Shared options") var nested: Nested
    @Argument(help: "From.") var source: String
    @Argument(help: "To.") var targets: [String] = []
    @Option(name: [.short, .customLong("max-size")]) var maximumSize = 10
    @Option(name: .customShort("D", allowingJoined: true)) var defines:
      [String] = []
    @Option(name: .customLong("odd", withSingleDash: true)) var odd: Double?
    @Option(parsing: .upToNextOption) var many: [Int] = []
    @Option(parsing: .unconditional) var raw: String?
    @Option(parsing: .scanningForValue) var scanned: String?
    @Flag(inversion: .prefixedNo) var cache = true
    @Flag(inversion: .prefixedEnableDisable, exclusivity: .exclusive) var log:
      Bool
    @Flag(help: "How high.") var level = Level.low
    @Option(transform: { "<\($0)>" }) var transformed = "none"
    var notParsed = 7
  }

  struct Pass: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "pass")
    @Flag(name: .shortAndLong) var quiet = false
    @Argument(parsing: .captureForPassthrough) var rest: [String] = []
  }

  struct Rest: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "rest")
    @Option var number: Int?
    @Argument var first: String?
    @Argument(parsing: .allUnrecognized) var others: [String] = []
  }
}

enum Direct {
  @DirectParsing
  struct Shared: ParsableArguments {
    @Flag(name: .shortAndLong, help: "Say more.") var verbose: Int
    @Option(help: "A color.") var color = Color.red

    func validate() throws {
      if verbose > 3 { throw ValidationError("Too verbose.") }
    }
  }

  @DirectParsing
  struct Nested: ParsableArguments {
    @OptionGroup var shared: Shared
    @Option(name: .customLong(prefix + "-name")) var computed: String?
  }

  @DirectParsing
  struct Root: ParsableCommand {
    static let configuration = CommandConfiguration(
      commandName: "root", version: "1.2.3",
      subcommands: [Copy.self, Pass.self, Rest.self],
      defaultSubcommand: Copy.self
    )
    @Flag var rootFlag = false
  }

  @DirectParsing
  struct Copy: ParsableCommand {
    static let configuration = CommandConfiguration(
      commandName: "copy", aliases: ["cp"])
    @ParentCommand var root: Root
    @OptionGroup(title: "Shared options") var nested: Nested
    @Argument(help: "From.") var source: String
    @Argument(help: "To.") var targets: [String] = []
    @Option(name: [.short, .customLong("max-size")]) var maximumSize = 10
    @Option(name: .customShort("D", allowingJoined: true)) var defines:
      [String] = []
    @Option(name: .customLong("odd", withSingleDash: true)) var odd: Double?
    @Option(parsing: .upToNextOption) var many: [Int] = []
    @Option(parsing: .unconditional) var raw: String?
    @Option(parsing: .scanningForValue) var scanned: String?
    @Flag(inversion: .prefixedNo) var cache = true
    @Flag(inversion: .prefixedEnableDisable, exclusivity: .exclusive) var log:
      Bool
    @Flag(help: "How high.") var level = Level.low
    @Option(transform: { "<\($0)>" }) var transformed = "none"
    var notParsed = 7
  }

  @DirectParsing
  struct Pass: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "pass")
    @Flag(name: .shortAndLong) var quiet = false
    @Argument(parsing: .captureForPassthrough) var rest: [String] = []
  }

  @DirectParsing
  struct Rest: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "rest")
    @Option var number: Int?
    @Argument var first: String?
    @Argument(parsing: .allUnrecognized) var others: [String] = []
  }
}

// Commands with the macro that have option groups without it, and the reverse.

struct PlainDestination: ParsableArguments {
  @Argument var destination: String
  @Option var mode: Int?
  var notParsed = ["a"]
}

@DirectParsing
struct DirectDestination: ParsableArguments {
  @Argument var destination: String
  @Option var mode: Int?
  var notParsed = ["a"]
}

enum Mixed {
  struct Reflected: ParsableCommand {
    @Argument var source: String
    @OptionGroup var group: PlainDestination
    @Argument var rest: [Int] = []
  }

  @DirectParsing
  struct Direct: ParsableCommand {
    @Argument var source: String
    @OptionGroup var group: PlainDestination
    @Argument var rest: [Int] = []
  }

  struct ReflectedWithDirect: ParsableCommand {
    @Argument var source: String
    @OptionGroup var group: DirectDestination
    @Argument var rest: [Int] = []
  }
}

@DirectParsing @MainActor
struct OnMainActor: ParsableCommand {
  @Option var name = "none"
}

@DirectParsing
struct UnusualNames: ParsableCommand {
  struct String {}
  struct Int {}
  @Option var number: Swift.Int?
  @Flag var `default` = false

  init() {}
  init(from path: Swift.String) {}
}

@Suite struct DirectParsingTests {
  /// What parsing `arguments` gives: the values, or the message and exit code.
  private func outcome(
    of root: any ParsableCommand.Type, _ arguments: [String]
  ) -> String {
    do {
      let command = try root.parseAsRoot(arguments)
      return "\(command)".replacingOccurrences("Reflected", "Direct")
    } catch {
      return "\(root.exitCode(for: error).rawValue): "
        + root.fullMessage(for: error, columns: 80)
    }
  }

  private func expectSame(_ arguments: [String]) {
    #expect(
      outcome(of: Direct.Root.self, arguments)
        == outcome(of: Reflected.Root.self, arguments),
      "\(arguments)")
  }

  @Test(arguments: [
    "", "a", "a b c", "copy a", "cp a b", "--root-flag a", "--root-flag",
    "a --enable-log", "copy a --enable-log",
    "copy a --enable-log -vv --color green",
    "a --disable-log --enable-log", "a --enable-log -vvvv",
    "a --enable-log --color blue", "a --enable-log --color",
    "a --enable-log --computed-name x", "a --enable-log --computed-nam x",
    "a --enable-log -m 5", "a --enable-log --max-size=5",
    "a --enable-log -m five", "a --enable-log -vm 5", "a --enable-log -mv 5",
    "a --enable-log -DX=1 -D Y", "a --enable-log -odd 2.5",
    "a --enable-log -od",
    "a --enable-log --many 1 2 3 -v b", "--enable-log --many 1 x",
    "a --enable-log --raw --verbose", "a --enable-log --scanned -v b",
    "a --enable-log --no-cache", "a --enable-log --cache --no-cache",
    "a --enable-log --high", "a --enable-log -l --high", "a --enable-log --lo",
    "a --enable-log --transformed t", "a --enable-log --raw=",
    "a --enable-log=1",
    "--enable-log -- -v --color", "--enable-log -- a -- b", "--", "-", "-x",
    "-vx a",
    "a --not-parsed 3", "--version", "copy --version", "--help", "-h",
    "copy --help", "copy --help-hidden", "help", "help copy", "help nosuch",
    "copy a --nope", "copy --nope --help", "nosuch --enable-log",
    "pass", "pass -q a", "pass a -q", "pass --nope -- x", "pass -- -q",
    "pass -h",
    "rest", "rest --number 1 a --x -y b", "rest a --number", "rest --number x",
    "rest -- --number 1", "--experimental-dump-help",
    "--generate-completion-script zsh", "--generate-completion-script bash",
    "--generate-completion-script fish", "--generate-completion-script csh",
  ])
  func sameAsReflecting(_ line: String) {
    expectSame(line.split(separator: " ").map(String.init))
  }

  @Test(arguments: [
    "", "a", "a b", "a b 1 2", "a b c", "a --mode 1 b", "--mode x a b",
    "a b --nope", "a --help", "-- a b -1",
  ])
  func mixedWithReflected(_ line: String) {
    let arguments = line.split(separator: " ").map(String.init)
    func normalized(_ command: any ParsableCommand.Type) -> String {
      outcome(of: command, arguments)
        .replacingOccurrences("DirectWithDirect", "X")
        .replacingOccurrences("reflected-with-direct", "x")
        .replacingOccurrences("DirectDestination", "PlainDestination")
        .replacingOccurrences("Reflected", "X")
        .replacingOccurrences("reflected", "x")
        .replacingOccurrences("Direct", "X")
        .replacingOccurrences("direct", "x")
    }
    let expected = normalized(Mixed.Reflected.self)
    #expect(normalized(Mixed.Direct.self) == expected)
    #expect(normalized(Mixed.ReflectedWithDirect.self) == expected)
  }

  @Test func positionalsOfGroupsAreInOrder() throws {
    let command = try Mixed.Direct.parse(["from", "to", "3"])
    #expect(command.source == "from")
    #expect(command.group.destination == "to")
    #expect(command.group.notParsed == ["a"])
    #expect(command.rest == [3])
  }

  @Test @MainActor func unusualDeclarations() throws {
    #expect(try OnMainActor.parse(["--name", "x"]).name == "x")
    let command = try UnusualNames.parse(["--number", "3", "--default"])
    #expect(command.number == 3)
    #expect(command.default)
  }

  @Test func validLinesSucceed() {
    for line in [
      ["a", "--enable-log"], ["pass", "-q", "a"], ["rest", "a", "-x"],
    ] {
      #expect(!outcome(of: Direct.Root.self, line).contains("Error"))
    }
  }

  /// Lines made of pieces in every order find what nobody thought of.
  @Test(arguments: 1...8) func arrangementsAreTheSame(seed: UInt64) {
    let pieces = [
      "copy", "pass", "rest", "a", "--enable-log", "-v", "-vm", "5", "--color",
      "green", "--", "-Dx", "-odd", "1.5", "--many", "--raw", "--scanned",
      "--no-cache", "--high", "--computed-name", "--number", "--root-flag",
      "--max-size=3", "--nope", "-q", "", "--color=",
    ]
    var state = seed
    for count in 0..<14 {
      expectSame(
        (0..<(1 + count % 7)).map { _ in
          state =
            state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
          return pieces[Int((state >> 33) % UInt64(pieces.count))]
        })
    }
  }
}

extension String {
  fileprivate func replacingOccurrences(_ old: String, _ new: String) -> String
  {
    split(separator: old, omittingEmptySubsequences: false)
      .joined(separator: new)
  }
}
#endif
