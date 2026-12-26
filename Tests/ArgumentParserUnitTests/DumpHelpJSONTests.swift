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

import ArgumentParserToolInfo
import Foundation
import Testing

@testable import ArgumentParser

/// Compares the JSON for help dumps with the output of Foundation's
/// `JSONEncoder`.
@Suite struct DumpHelpJSONTests {
  @Test func commands() throws {
    try expectFoundationJSON(for: DumpHelpGenerationTests.A.self)
    try expectFoundationJSON(for: DumpHelpGenerationTests.B.self)
    try expectFoundationJSON(for: DumpHelpGenerationTests.C.self)
    try expectFoundationJSON(
      for: DefaultAsFlagDumpHelpTests.DefaultAsFlagCommand.self)
    try expectFoundationJSON(
      for: SerializedTests.CompletionScriptTests.Base.self)
  }

  @Test func everyProperty() throws {
    try expectFoundationJSON(for: Self.toolInfo(string: "string"))
    for string in Self.oddStrings {
      try expectFoundationJSON(for: Self.toolInfo(string: string))
    }
  }

  @Test func absentAndEmptyValues() throws {
    var toolInfo = Self.toolInfo(string: "")
    toolInfo.serializationVersion = -1
    toolInfo.command.subcommands = []
    toolInfo.command.aliases = []
    toolInfo.command.arguments?[0].names = []
    toolInfo.command.arguments?[0].allValueDescriptions = [:]
    toolInfo.command.arguments?[0].preferredName = nil
    toolInfo.command.arguments?[0].completionKind = .list(values: [])
    try expectFoundationJSON(for: toolInfo)
    // Decoded, because naming the case is a deprecation warning.
    toolInfo.command.arguments?[0].completionKind = try JSONDecoder().decode(
      ArgumentInfoV0.CompletionKindV0.self,
      from: Data(#"{"customDeprecated":{}}"#.utf8))
    try expectFoundationJSON(for: toolInfo)
    toolInfo.command.arguments = nil
    toolInfo.command.superCommands = nil
    toolInfo.command.abstract = nil
    try expectFoundationJSON(for: toolInfo)
  }

  @Test func sortedKeys() throws {
    let keys =
      ["a", "B", "b", "A", "10", "9", "a1", "a-1", "a_1", "f", "é"]
      + Self.oddStrings
    var toolInfo = Self.toolInfo(string: "string")
    toolInfo.command.arguments?[0].allValueDescriptions =
      Dictionary(uniqueKeysWithValues: zip(keys, keys.reversed()))
    try expectFoundationJSON(for: toolInfo)
  }
}

extension DumpHelpJSONTests {
  static let oddStrings =
    (0...0x20).compactMap(Unicode.Scalar.init).map { "a\($0)b" } + [
      "\"quoted\"", "back\\slash", "/usr/bin/swift", "</script>", "\r\n",
      "\u{7F}", "\u{80}", "\u{2028}\u{2029}", "\u{FEFF}", "\u{FFFF}",
      "e\u{301}g", "ß", "日本語", "👩‍👩‍👧", "\u{10FFFF}",
    ]

  /// A tool info with a value for every property, and every kind of completion.
  static func toolInfo(string: String) -> ToolInfoV0 {
    let completionKinds: [ArgumentInfoV0.CompletionKindV0?] = [
      .list(values: [string, "b"]), .file(extensions: [string]), .directory,
      .shellCommand(command: string), .custom, .customAsync, nil,
    ]
    let name = ArgumentInfoV0.NameInfoV0(kind: .long, name: string)
    let arguments = completionKinds.map { completionKind in
      ArgumentInfoV0(
        kind: .option,
        shouldDisplay: true,
        sectionTitle: string,
        isOptional: false,
        isRepeating: true,
        parsingStrategy: .upToNextOption,
        names: [name, .init(kind: .short, name: "s")],
        preferredName: name,
        valueName: string,
        defaultValue: string,
        allValueStrings: [string, "b"],
        allValueDescriptions: [string: string, "b": "B"],
        completionKind: completionKind,
        abstract: string,
        discussion: string)
    }
    func command(subcommands: [CommandInfoV0]) -> CommandInfoV0 {
      CommandInfoV0(
        superCommands: [string],
        shouldDisplay: false,
        commandName: string,
        aliases: [string, "b"],
        abstract: string,
        discussion: string,
        defaultSubcommand: string,
        subcommands: subcommands,
        arguments: arguments)
    }
    return ToolInfoV0(command: command(subcommands: [command(subcommands: [])]))
  }

  func expectFoundationJSON(
    for toolInfo: ToolInfoV0, sourceLocation: SourceLocation = #_sourceLocation
  ) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    let expected = try encoder.encode(toolInfo)
    #expect(
      Data(JSONValue(toolInfo).rendered().utf8) == expected,
      sourceLocation: sourceLocation)
  }

  func expectFoundationJSON<T: ParsableCommand>(
    for type: T.Type, sourceLocation: SourceLocation = #_sourceLocation
  ) throws {
    try expectFoundationJSON(
      for: ToolInfoV0(commandStack: [type]), sourceLocation: sourceLocation)
  }
}
