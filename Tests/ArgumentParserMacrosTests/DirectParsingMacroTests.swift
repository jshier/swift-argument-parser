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

#if MacroTests && os(macOS)
import ArgumentParserMacrosPlugin
import MacroTesting
import Testing

@Suite(.macros([DirectParsingMacro.self], record: .failed))
struct DirectParsingMacroTests {
  @Test func everyWrapper() {
    assertMacro {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        static let configuration = CommandConfiguration()
        @Argument(help: "The files.") var files: [String] = []
        @Option(name: .shortAndLong) var outputPath: String?
        @Flag var verbose = false
        @OptionGroup(title: "Shared") var shared: SharedOptions
        @ParentCommand var parent: Root
        @ArgumentParser.Flag(name: .short) var quiet: Int
        var state = 0, count: Int { 1 }
        let id = 1
        var observed = 0 { didSet {} }
      }
      """
    } expansion: {
      """
      struct Command: ParsableCommand {
        static let configuration = CommandConfiguration()
        @Argument(help: "The files.") var files: [String] = []
        @Option(name: .shortAndLong) var outputPath: String?
        @Flag var verbose = false
        @OptionGroup(title: "Shared") var shared: SharedOptions
        @ParentCommand var parent: Root
        @ArgumentParser.Flag(name: .short) var quiet: Int
        var state = 0, count: Int { 1 }
        let id = 1
        var observed = 0 { didSet {} }

        nonisolated static var _propertyCount: Swift.Int {
          9
        }

        nonisolated static func _propertyIndex(
          _ kind: ArgumentParser._PropertyNameKind, _ name: Swift.String
        ) -> Swift.Int? {
          switch kind {
          case .long:
            switch name {
            case "output-path":
              return 1
            case "verbose":
              return 2
            default:
              return nil
            }
          case .short:
            switch name {
            case "o":
              return 1
            case "q":
              return 5
            default:
              return nil
            }
          default:
            return nil
          }
        }

        nonisolated mutating func _visitProperty(
          at index: Swift.Int, _ visitor: inout ArgumentParser._PropertyVisitor
        ) throws {
          switch index {
          case 0:
            try visitor.visit(&self._files, "_files")
          case 1:
            try visitor.visit(&self._outputPath, "_outputPath", isNameKnown: true)
          case 2:
            try visitor.visit(&self._verbose, "_verbose", isNameKnown: true)
          case 3:
            try visitor.visit(&self._shared, "_shared")
          case 4:
            try visitor.visit(&self._parent, "_parent")
          case 5:
            try visitor.visit(&self._quiet, "_quiet", isNameKnown: true)
          case 6:
            visitor.visit(unparsed: "state")
          case 7:
            visitor.visit(unparsed: "id")
          case 8:
            visitor.visit(unparsed: "observed")
          default:
            break
          }
        }
      }
      """
    }
  }

  @Test func knownNames() {
    assertMacro {
      """
      @DirectParsing
      public struct Options: ParsableArguments {
        @Option var myURLSession: String
        @Option var `default`: String
        @Option(name: [.customLong("a-b"), .customShort("c", allowingJoined: true), .short]) var first: String
        @Option(name: .customLong("fd", withSingleDash: true)) var descriptor: Int
        @Option(name: "-x --extra -long") var literal: String
        @Flag var count: Int
        @Flag(name: .customLong("on")) var on: Bool
        public init() {}
      }
      """
    } expansion: {
      """
      public struct Options: ParsableArguments {
        @Option var myURLSession: String
        @Option var `default`: String
        @Option(name: [.customLong("a-b"), .customShort("c", allowingJoined: true), .short]) var first: String
        @Option(name: .customLong("fd", withSingleDash: true)) var descriptor: Int
        @Option(name: "-x --extra -long") var literal: String
        @Flag var count: Int
        @Flag(name: .customLong("on")) var on: Bool
        public init() {}

        public nonisolated static var _propertyCount: Swift.Int {
          7
        }

        public nonisolated static func _propertyIndex(
          _ kind: ArgumentParser._PropertyNameKind, _ name: Swift.String
        ) -> Swift.Int? {
          switch kind {
          case .long:
            switch name {
            case "my-url-session":
              return 0
            case "default":
              return 1
            case "a-b":
              return 2
            case "extra":
              return 4
            case "count":
              return 5
            case "on":
              return 6
            default:
              return nil
            }
          case .short:
            switch name {
            case "c", "f":
              return 2
            case "x":
              return 4
            default:
              return nil
            }
          case .longWithSingleDash:
            switch name {
            case "fd":
              return 3
            case "long":
              return 4
            default:
              return nil
            }

          }
        }

        public nonisolated mutating func _visitProperty(
          at index: Swift.Int, _ visitor: inout ArgumentParser._PropertyVisitor
        ) throws {
          switch index {
          case 0:
            try visitor.visit(&self._myURLSession, "_myURLSession", isNameKnown: true)
          case 1:
            try visitor.visit(&self._default, "_default", isNameKnown: true)
          case 2:
            try visitor.visit(&self._first, "_first", isNameKnown: true)
          case 3:
            try visitor.visit(&self._descriptor, "_descriptor", isNameKnown: true)
          case 4:
            try visitor.visit(&self._literal, "_literal", isNameKnown: true)
          case 5:
            try visitor.visit(&self._count, "_count", isNameKnown: true)
          case 6:
            try visitor.visit(&self._on, "_on", isNameKnown: true)
          default:
            break
          }
        }
      }
      """
    }
  }

  @Test func unknownNames() {
    assertMacro {
      """
      @DirectParsing
      struct Options: ParsableArguments {
        @Option(name: name) var computed: String
        @Option(name: .customLong("\\(prefix)-x")) var interpolated: String
        @Option(name: [.long, other]) var partly: String
        @Option(name: "nodashes") var invalid: String
        @Option var größe: String
        @Flag(inversion: .prefixedNo) var inverted = true
        @Flag var mode: Mode = .first
        @Flag var modes: [Mode] = []
      }
      """
    } expansion: {
      #"""
      struct Options: ParsableArguments {
        @Option(name: name) var computed: String
        @Option(name: .customLong("\(prefix)-x")) var interpolated: String
        @Option(name: [.long, other]) var partly: String
        @Option(name: "nodashes") var invalid: String
        @Option var größe: String
        @Flag(inversion: .prefixedNo) var inverted = true
        @Flag var mode: Mode = .first
        @Flag var modes: [Mode] = []

        nonisolated static var _propertyCount: Swift.Int {
          8
        }

        nonisolated mutating func _visitProperty(
          at index: Swift.Int, _ visitor: inout ArgumentParser._PropertyVisitor
        ) throws {
          switch index {
          case 0:
            try visitor.visit(&self._computed, "_computed", isNameKnown: false)
          case 1:
            try visitor.visit(&self._interpolated, "_interpolated", isNameKnown: false)
          case 2:
            try visitor.visit(&self._partly, "_partly", isNameKnown: false)
          case 3:
            try visitor.visit(&self._invalid, "_invalid", isNameKnown: false)
          case 4:
            try visitor.visit(&self._größe, "_größe", isNameKnown: false)
          case 5:
            try visitor.visit(&self._inverted, "_inverted", isNameKnown: false)
          case 6:
            try visitor.visit(&self._mode, "_mode", isNameKnown: false)
          case 7:
            try visitor.visit(&self._modes, "_modes", isNameKnown: false)
          default:
            break
          }
        }
      }
      """#
    }
  }

  @Test func conditionalCompilation() {
    assertMacro {
      """
      @DirectParsing
      package struct Options: ParsableArguments {
        @Flag var always = false
        #if DEBUG
        @Flag var trace = false
        #elseif os(Linux)
        var plain = 0
        #else
        #endif
        @Argument var last: String
      }
      """
    } expansion: {
      """
      package struct Options: ParsableArguments {
        @Flag var always = false
        #if DEBUG
        @Flag var trace = false
        #elseif os(Linux)
        var plain = 0
        #else
        #endif
        @Argument var last: String

        package nonisolated static var _propertyCount: Swift.Int {
          4
        }

        package nonisolated static func _propertyIndex(
          _ kind: ArgumentParser._PropertyNameKind, _ name: Swift.String
        ) -> Swift.Int? {
          switch kind {
          case .long:
            switch name {
            case "always":
              return 0
            #if DEBUG
            case "trace":
              return 1
            #elseif os(Linux)
            #else
            #endif
            default:
              return nil
            }
          default:
            return nil
          }
        }

        package nonisolated mutating func _visitProperty(
          at index: Swift.Int, _ visitor: inout ArgumentParser._PropertyVisitor
        ) throws {
          switch index {
          case 0:
            try visitor.visit(&self._always, "_always", isNameKnown: true)
          #if DEBUG
          case 1:
            try visitor.visit(&self._trace, "_trace", isNameKnown: true)
          #elseif os(Linux)
          case 2:
            visitor.visit(unparsed: "plain")
          #else
          #endif
          case 3:
            try visitor.visit(&self._last, "_last")
          default:
            break
          }
        }
      }
      """
    }
  }

  @Test func accessOfAnExtension() {
    assertMacro {
      """
      public extension Root {
        @DirectParsing
        struct Inherits: ParsableCommand {}
        @DirectParsing
        internal struct Overrides: ParsableCommand {}
      }
      """
    } expansion: {
      """
      public extension Root {
        struct Inherits: ParsableCommand {

          public nonisolated static var _propertyCount: Swift.Int {
            0
          }
      }
        internal struct Overrides: ParsableCommand {

          nonisolated static var _propertyCount: Swift.Int {
            0
          }
      }
      }
      """
    }
  }

  @Test func attributeInACondition() {
    assertMacro {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        #if DEBUG
        @Option
        #endif
        var name: String?
      }
      """
    } diagnostics: {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        #if DEBUG
        ╰─ 🛑 '@DirectParsing' can't read attributes in a condition; put the whole property in '#if'
        @Option
        #endif
        var name: String?
      }
      """
    }
  }

  @Test func anotherInitializer() {
    assertMacro {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        @Option(name: .long) var name: String?
        init(from path: String) {}
      }
      """
    } expansion: {
      """
      struct Command: ParsableCommand {
        @Option(name: .long) var name: String?
        init(from path: String) {}

        nonisolated static var _propertyCount: Swift.Int {
          1
        }

        nonisolated static func _propertyIndex(
          _ kind: ArgumentParser._PropertyNameKind, _ name: Swift.String
        ) -> Swift.Int? {
          switch kind {
          case .long:
            switch name {
            case "name":
              return 0
            default:
              return nil
            }
          default:
            return nil
          }
        }

        nonisolated mutating func _visitProperty(
          at index: Swift.Int, _ visitor: inout ArgumentParser._PropertyVisitor
        ) throws {
          switch index {
          case 0:
            try visitor.visit(&self._name, "_name", isNameKnown: true)
          default:
            break
          }
        }
      }
      """
    }
  }

  @Test func withoutProperties() {
    assertMacro {
      """
      @DirectParsing
      struct Root: ParsableCommand {}
      """
    } expansion: {
      """
      struct Root: ParsableCommand {

          nonisolated static var _propertyCount: Swift.Int {
            0
          }
      }
      """
    }
  }

  @Test func refusals() {
    assertMacro {
      """
      @DirectParsing
      final class Command: ParsableCommand {}
      """
    } diagnostics: {
      """
      @DirectParsing
      ┬─────────────
      ╰─ 🛑 '@DirectParsing' can only be applied to a structure
      final class Command: ParsableCommand {}
      """
    }
    assertMacro {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        init() {}
        init(from decoder: any Decoder) throws {}
      }
      """
    } diagnostics: {
      """
      @DirectParsing
      struct Command: ParsableCommand {
        init() {}
        init(from decoder: any Decoder) throws {}
        ┬────────────────────────────────────────
        ╰─ 🛑 '@DirectParsing' needs the synthesized 'init(from:)', since it doesn't call one that's written out
      }
      """
    }
  }
}
#endif
