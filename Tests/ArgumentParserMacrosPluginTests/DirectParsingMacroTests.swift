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
        public static var _handsOverProperties: Bool {
          true
        }

        public mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {
          describer.reserveCapacity(5)
          describer.describe("name", &_name)
          describer.describe("verbose", &_verbose)
          describer.describe("files", &_files)
          describer.describe("shared", &_shared)
          describer.describe("parent", &_parent)
        }

        public mutating func _decodeProperties(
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
        public static var _handsOverProperties: Bool {
          true
        }

        public mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {
          describer.reserveCapacity(1)
          describer.describe("count", &_count)
        }

        public mutating func _decodeProperties(
          from decoder: ArgumentParser._PropertyDecoder
        ) throws {
          try decoder.decode("count", into: &_count)
        }
      }
      """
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
        public static var _handsOverProperties: Bool {
          true
        }

        public mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {

        }

        public mutating func _decodeProperties(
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
        public static var _handsOverProperties: Bool {
          true
        }

        public mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {
          describer.reserveCapacity(3)
          describer.describe("default", &_default)
          describer.describe("dry run", &`_dry run`)
          describer.describe("größe", &_größe)
        }

        public mutating func _decodeProperties(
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
        public static var _handsOverProperties: Bool {
          true
        }

        public mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {
          describer.reserveCapacity(3)
          describer.describe("first", &_first)
          #if os(macOS)
          describer.describe("second", &_second)
          #elseif DEBUG && os(Linux)
          describer.describe("third", &_third)
          #else

          #endif
          describer.describe("last", &_last)
        }

        public mutating func _decodeProperties(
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
        public static var _handsOverProperties: Bool {
          true
        }

        public mutating func _describeProperties(
          to describer: inout ArgumentParser._PropertyDescriber
        ) {
          describer.reserveCapacity(1)
          describer.describe("name", &_name)
        }

        public mutating func _decodeProperties(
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
