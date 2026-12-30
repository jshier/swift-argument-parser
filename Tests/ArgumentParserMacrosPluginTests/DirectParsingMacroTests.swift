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

#if Macros && os(macOS)
import ArgumentParserMacrosPlugin
import MacroTesting
import Testing

@Suite(.macros([DirectParsingMacro.self], record: .missing))
struct DirectParsingMacroTests {
  @Test func everyPropertyWrapper() {
    assertMacro {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "A command.")
        @Option(name: .shortAndLong, help: "A name.") var name: String?
        @Flag private var verbose = false
        @ArgumentParser.Argument var files: [String] = []
        @OptionGroup<Shared> var shared
        @ParentCommand var parent: Parent
        var unparsed = 7
        var computed: Int { unparsed * 2 }
        @available(macOS 13, *) func helper() {}
      }
      """
    } expansion: {
      """
      struct Command: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "A command.")
        @Option(name: .shortAndLong, help: "A name.") var name: String?
        @Flag private var verbose = false
        @ArgumentParser.Argument var files: [String] = []
        @OptionGroup<Shared> var shared
        @ParentCommand var parent: Parent
        var unparsed = 7
        var computed: Int { unparsed * 2 }
        @available(macOS 13, *) func helper() {}
      }

      extension Command {
        public nonisolated static var _handsOverProperties: Swift.Bool {
          true
        }

        public nonisolated mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {
          describer.expectProperties(5)
          describer.describe("name", &_name, long: "name", short: "n")
          describer.describe("verbose", &_verbose, long: "verbose", short: nil)
          describer.describe("files", &_files)
          describer.describe("shared", &_shared)
          describer.describe("parent", &_parent)
        }

        public nonisolated mutating func _decodeProperties(
          from decoder: ArgumentParser._PropertyDecoder
        ) throws {
          try decoder.decode("name", into: &_name)
          try decoder.decode("verbose", into: &_verbose)
          try decoder.decode("files", into: &_files)
          try decoder.decode("shared", into: &_shared)
          try decoder.decode("parent", into: &_parent)
        }
      }
      """
    }
  }

  @Test func publicTypeInAnother() {
    assertMacro {
      """
      extension Outer {
        @DirectParsing
        public struct Options: ParsableArguments {
          @Option public var count = 2
          public init() {}
        }
      }
      """
    } expansion: {
      """
      extension Outer {
        public struct Options: ParsableArguments {
          @Option public var count = 2
          public init() {}
        }
      }

      extension Outer.Options {
        public nonisolated static var _handsOverProperties: Swift.Bool {
          true
        }

        public nonisolated mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {
          describer.expectProperties(1)
          describer.describe("count", &_count, long: "count", short: nil)
        }

        public nonisolated mutating func _decodeProperties(
          from decoder: ArgumentParser._PropertyDecoder
        ) throws {
          try decoder.decode("count", into: &_count)
        }
      }
      """
    }
  }

  @Test func names() {
    assertMacro {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        @Option(name: .long) var myURLSession: String
        @Option(name: .short) var output: String
        @Option(name: .shortAndLong) var jobs = 1
        @Option(name: [.customShort("D"), .customLong("def ine")]) var define: [String] = []
        @Flag(name: [.long, .customShort("q")], help: "Quiet.") var beQuiet: Bool = false
        @ArgumentParser.Option var plain: Int
        @Option(name: .customLong("std", withSingleDash: true)) var std: Int
        @Option(name: .customShort("I", allowingJoined: true)) var include: Int
        @Option(name: [.long, .customLong("other")]) var twoLong: Int
        @Option(name: "--literal -l") var literal: Int
        @Option(name: names) var computed: Int
        @Option(name: .customLong("\\(prefix)-x")) var interpolated: Int
        @Option var größe: Int
        @Flag(inversion: .prefixedNo) var inverted = true
        @Flag var level = Level.low
        @Flag var required: Bool
        @Setting(name: .long) var aliased: Int
      }
      """
    } expansion: {
      #"""
      struct Command: ParsableCommand {
        @Option(name: .long) var myURLSession: String
        @Option(name: .short) var output: String
        @Option(name: .shortAndLong) var jobs = 1
        @Option(name: [.customShort("D"), .customLong("def ine")]) var define: [String] = []
        @Flag(name: [.long, .customShort("q")], help: "Quiet.") var beQuiet: Bool = false
        @ArgumentParser.Option var plain: Int
        @Option(name: .customLong("std", withSingleDash: true)) var std: Int
        @Option(name: .customShort("I", allowingJoined: true)) var include: Int
        @Option(name: [.long, .customLong("other")]) var twoLong: Int
        @Option(name: "--literal -l") var literal: Int
        @Option(name: names) var computed: Int
        @Option(name: .customLong("\(prefix)-x")) var interpolated: Int
        @Option var größe: Int
        @Flag(inversion: .prefixedNo) var inverted = true
        @Flag var level = Level.low
        @Flag var required: Bool
        @Setting(name: .long) var aliased: Int
      }

      extension Command {
        public nonisolated static var _handsOverProperties: Swift.Bool {
          true
        }

        public nonisolated mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {
          describer.expectProperties(17)
          describer.describe("myURLSession", &_myURLSession, long: "my-url-session", short: nil)
          describer.describe("output", &_output, long: nil, short: "o")
          describer.describe("jobs", &_jobs, long: "jobs", short: "j")
          describer.describe("define", &_define, long: "def ine", short: "D")
          describer.describe("beQuiet", &_beQuiet, long: "be-quiet", short: "q")
          describer.describe("plain", &_plain, long: "plain", short: nil)
          describer.describe("std", &_std)
          describer.describe("include", &_include)
          describer.describe("twoLong", &_twoLong)
          describer.describe("literal", &_literal)
          describer.describe("computed", &_computed)
          describer.describe("interpolated", &_interpolated)
          describer.describe("größe", &_größe)
          describer.describe("inverted", &_inverted)
          describer.describe("level", &_level)
          describer.describe("required", &_required)
          describer.describe("aliased", &_aliased)
        }

        public nonisolated mutating func _decodeProperties(
          from decoder: ArgumentParser._PropertyDecoder
        ) throws {
          try decoder.decode("myURLSession", into: &_myURLSession)
          try decoder.decode("output", into: &_output)
          try decoder.decode("jobs", into: &_jobs)
          try decoder.decode("define", into: &_define)
          try decoder.decode("beQuiet", into: &_beQuiet)
          try decoder.decode("plain", into: &_plain)
          try decoder.decode("std", into: &_std)
          try decoder.decode("include", into: &_include)
          try decoder.decode("twoLong", into: &_twoLong)
          try decoder.decode("literal", into: &_literal)
          try decoder.decode("computed", into: &_computed)
          try decoder.decode("interpolated", into: &_interpolated)
          try decoder.decode("größe", into: &_größe)
          try decoder.decode("inverted", into: &_inverted)
          try decoder.decode("level", into: &_level)
          try decoder.decode("required", into: &_required)
          try decoder.decode("aliased", into: &_aliased)
        }
      }
      """#
    }
  }

  @Test func noProperties() {
    assertMacro {
      """
      @DirectParsing
      struct Root: ParsableCommand {
      }
      """
    } expansion: {
      """
      struct Root: ParsableCommand {
      }

      extension Root {
        public nonisolated static var _handsOverProperties: Swift.Bool {
          true
        }

        public nonisolated mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {

        }

        public nonisolated mutating func _decodeProperties(
          from decoder: ArgumentParser._PropertyDecoder
        ) throws {

        }
      }
      """
    }
  }

  @Test func escapedNames() {
    assertMacro {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        @Flag var `default` = false
        @Flag var `dry run` = false
        @Flag var größe = false
      }
      """
    } expansion: {
      """
      struct Command: ParsableCommand {
        @Flag var `default` = false
        @Flag var `dry run` = false
        @Flag var größe = false
      }

      extension Command {
        public nonisolated static var _handsOverProperties: Swift.Bool {
          true
        }

        public nonisolated mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {
          describer.expectProperties(3)
          describer.describe("default", &_default, long: "default", short: nil)
          describer.describe("dry run", &`_dry run`, long: "dry run", short: nil)
          describer.describe("größe", &_größe)
        }

        public nonisolated mutating func _decodeProperties(
          from decoder: ArgumentParser._PropertyDecoder
        ) throws {
          try decoder.decode("default", into: &_default)
          try decoder.decode("dry run", into: &`_dry run`)
          try decoder.decode("größe", into: &_größe)
        }
      }
      """
    }
  }

  @Test func conditionalProperties() {
    assertMacro {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        @Flag var first = false
        #if os(macOS)
        @Flag var second = false
        #elseif DEBUG && os(Linux)
        @Option var third: Int
        #else
        var unparsed = 1
        #endif
        #if DEBUG
        var alsoUnparsed = 1
        #endif
        @Flag var last = false
      }
      """
    } expansion: {
      """
      struct Command: ParsableCommand {
        @Flag var first = false
        #if os(macOS)
        @Flag var second = false
        #elseif DEBUG && os(Linux)
        @Option var third: Int
        #else
        var unparsed = 1
        #endif
        #if DEBUG
        var alsoUnparsed = 1
        #endif
        @Flag var last = false
      }

      extension Command {
        public nonisolated static var _handsOverProperties: Swift.Bool {
          true
        }

        public nonisolated mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {
          describer.expectProperties(3)
          describer.describe("first", &_first, long: "first", short: nil)
          #if os(macOS)
          describer.describe("second", &_second, long: "second", short: nil)
          #elseif DEBUG && os(Linux)
          describer.describe("third", &_third, long: "third", short: nil)
          #else

          #endif
          describer.describe("last", &_last, long: "last", short: nil)
        }

        public nonisolated mutating func _decodeProperties(
          from decoder: ArgumentParser._PropertyDecoder
        ) throws {
          try decoder.decode("first", into: &_first)
          #if os(macOS)
          try decoder.decode("second", into: &_second)
          #elseif DEBUG && os(Linux)
          try decoder.decode("third", into: &_third)
          #else

          #endif
          try decoder.decode("last", into: &_last)
        }
      }
      """
    }
  }

  @Test func classesArentSupported() {
    assertMacro {
      """
      @DirectParsing
      final class Command: ParsableCommand {
        @Flag var verbose = false
      }
      """
    } diagnostics: {
      """
      @DirectParsing
      ┬─────────────
      ╰─ 🛑 '@DirectParsing' can only be attached to a structure
      final class Command: ParsableCommand {
        @Flag var verbose = false
      }
      """
    }
  }

  @Test func customDecodingIsntSupported() {
    assertMacro {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        @Flag var verbose = false
        init() {}
        init(from decoder: any Decoder) throws {}
        init(from text: String) {}
      }
      """
    } diagnostics: {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        @Flag var verbose = false
        init() {}
        init(from decoder: any Decoder) throws {}
        ┬───
        ╰─ 🛑 '@DirectParsing' sets properties without calling 'init(from:)'; remove one of them
        init(from text: String) {}
      }
      """
    }
  }

  @Test func otherAttributes() {
    assertMacro {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        @MyOption var name: String
        @MainActor var fine = 1
        #if DEBUG
        @nonobjc var limit = 1
        #endif
      }
      """
    } expansion: {
      """
      struct Command: ParsableCommand {
        @MyOption var name: String
        @MainActor var fine = 1
        #if DEBUG
        @nonobjc var limit = 1
        #endif
      }

      extension Command {
        public nonisolated static var _handsOverProperties: Swift.Bool {
          true
        }

        public nonisolated mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {
          describer.expectProperties(1)
          describer.describe("name", &_name)
        }

        public nonisolated mutating func _decodeProperties(
          from decoder: ArgumentParser._PropertyDecoder
        ) throws {
          try decoder.decode("name", into: &_name)
        }
      }
      """
    }
  }

  @Test func conditionalAttributesArentSupported() {
    assertMacro {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        #if DEBUG
        @Flag
        #endif
        var verbose = false
      }
      """
    } diagnostics: {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        #if DEBUG
        ╰─ 🛑 '@DirectParsing' doesn't support conditional attributes; put the condition around the whole property
        @Flag
        #endif
        var verbose = false
      }
      """
    }
  }
}
#endif
