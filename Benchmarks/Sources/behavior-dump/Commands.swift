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

// Commands that use the library's less common features, for comparing
// behavior.

struct Shapes: ParsableCommand {
  struct Failure: Error, CustomStringConvertible {
    var description: String { "not hexadecimal" }
  }

  enum Color: String, EnumerableFlag {
    case red, green, blue

    static func name(for value: Self) -> NameSpecification {
      value == .blue ? [.short, .long] : .long
    }

    static func help(for value: Self) -> ArgumentHelp? {
      value == .green ? "Green, for grass." : nil
    }
  }

  enum Shape: String, CaseIterable, ExpressibleByArgument {
    case circle, square
    var defaultValueDescription: String {
      self == .circle ? "A round shape." : "Four equal sides."
    }
  }

  static let configuration = CommandConfiguration(
    abstract: "Every kind of option.", version: "9",
    helpNames: [.long, .customShort("?")])

  @Option(name: [
    .short, .customLong("def"), .customShort("D", allowingJoined: true),
  ])
  var define: [String] = []
  @Option(name: .customLong("std", withSingleDash: true)) var std: String?
  @Option(parsing: .upToNextOption) var upTo: [Int] = [1, 2]
  @Option(parsing: .unconditional) var anything: String?
  @Option(parsing: .scanningForValue) var scanning: Int = 3
  @Option(transform: {
    guard let value = Int($0, radix: 16) else { throw Failure() }
    return value
  }) var hex = 255
  @Option(defaultAsFlag: "auto") var color: String?
  @Option(help: "The shape.") var shape = Shape.circle
  @Option(help: ArgumentHelp("Hidden.", visibility: .hidden)) var secret = 1.5
  @Option(help: ArgumentHelp("Private.", visibility: .private)) var own: Int?
  @Flag(exclusivity: .exclusive) var paint: Color = .red
  @Flag(exclusivity: .chooseLast) var other: Color?
  @Flag var all: [Color] = []
  @Flag(inversion: .prefixedEnableDisable) var cache: Bool
  @Flag(inversion: .prefixedNo, exclusivity: .chooseFirst) var index: Bool?
  @Flag(name: [.short, .long]) var level: Int
  @Argument(help: "The first.") var first: Int
  @Argument(completion: .file(extensions: ["txt"])) var rest: [String] = []
  @Argument(parsing: .postTerminator) var after: [String] = []
  var unparsed = 7
}

struct Unrecognized: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "unrecognized", aliases: ["un"])
  @Flag(name: .shortAndLong) var verbose = false
  @Option var name: String?
  @Argument(parsing: .allUnrecognized) var rest: [String] = []
}

struct Remaining: ParsableCommand {
  @Flag(name: .shortAndLong) var verbose = false
  @Option(parsing: .remaining) var rest: [String] = []
  @Argument var one: String?
}

struct Inner: ParsableArguments {
  @Option(help: "The innermost.") var depth: Int
  @Flag(name: .shortAndLong) var force = false

  func validate() throws {
    if depth > 9 { throw ValidationError("Too deep.") }
  }
}

struct Outer: ParsableArguments {
  @OptionGroup var inner: Inner
  @Option var name = "outer"
}

struct Parent: ParsableCommand {
  static let configuration = CommandConfiguration(
    subcommands: [Unrecognized.self, Child.self],
    groupedSubcommands: [
      CommandGroup(name: "Extra", subcommands: [Remaining.self])
    ])
  @OptionGroup(title: "Shared") var outer: Outer
}

struct Child: ParsableCommand {
  static let configuration = CommandConfiguration(
    abstract: "A child.", helpNames: .long)
  @OptionGroup var outer: Outer
  @OptionGroup(visibility: .hidden) var hidden: Hidden
  @ParentCommand var parent: Parent
  @Argument var value: String
}

struct Hidden: ParsableArguments {
  @Option(help: "Hidden by its group.") var trick = 4
}
