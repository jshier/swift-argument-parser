//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Argument Parser open source project
//
// Copyright (c) 2020 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
//===----------------------------------------------------------------------===//

internal import ArgumentParserToolInfo

internal struct DumpHelpGenerator {
  private var toolInfo: ToolInfoV0

  init(_ type: ParsableArguments.Type) {
    self.init(commandStack: [type.asCommand])
  }

  init(commandStack: [ParsableCommand.Type]) {
    self.toolInfo = ToolInfoV0(commandStack: commandStack)
  }

  func rendered() -> String {
    JSONValue(self.toolInfo).rendered()
  }
}

extension BidirectionalCollection where Element == ParsableCommand.Type {
  /// Returns the ArgumentSet for the last command in this stack, including
  /// help and version flags, when appropriate.
  fileprivate func allArguments(
    _ context: ArgumentSetContext
  ) -> ArgumentSet {
    guard
      var arguments = self.last.map({
        ArgumentSet(
          $0, visibility: .private, parent: nil,
          context: context)
      })
    else { return ArgumentSet() }
    self.versionArgumentDefinition().map { arguments.append($0) }
    self.helpArgumentDefinition().map { arguments.append($0) }
    return arguments
  }
}

extension ToolInfoV0 {
  init(commandStack: [ParsableCommand.Type]) {
    let context = ArgumentSetContext()
    context.sharesDefinitions = true
    self.init(
      command: CommandInfoV0(
        commandStack: commandStack, context: context))
    // FIXME: This is a hack to inject the help command into the tool info
    // instead we should try to lift this into the parseable command tree
    self.command.subcommands =
      (self.command.subcommands ?? []) + [
        CommandInfoV0(
          commandStack: commandStack + [HelpCommand.self],
          context: context)
      ]
  }
}

extension CommandInfoV0 {
  fileprivate init(
    commandStack: [ParsableCommand.Type], context: ArgumentSetContext
  ) {
    guard let command = commandStack.last else {
      preconditionFailure("commandStack must not be empty")
    }

    let parents = commandStack.dropLast()
    var superCommands = parents.map { $0._commandName }
    if let superName = parents.first?.configuration._superCommandName {
      superCommands.insert(superName, at: 0)
    }

    let configuration = command.configuration
    let defaultSubcommand = configuration.defaultSubcommand?
      .configuration.commandName
    let subcommands = configuration.subcommands
      .map { subcommand -> CommandInfoV0 in
        var commandStack = commandStack
        commandStack.append(subcommand)
        return CommandInfoV0(
          commandStack: commandStack, context: context)
      }
    let arguments =
      commandStack
      .allArguments(context)
      .compactMap(ArgumentInfoV0.init)

    self = CommandInfoV0(
      superCommands: superCommands,
      shouldDisplay: configuration.shouldDisplay,
      commandName: command._commandName,
      aliases: configuration.aliases,
      abstract: configuration.abstract,
      discussion: configuration.discussion,
      defaultSubcommand: defaultSubcommand,
      subcommands: subcommands,
      arguments: arguments)
  }
}

extension ArgumentInfoV0 {
  fileprivate init?(argument: ArgumentDefinition) {
    guard let kind = ArgumentInfoV0.KindV0(argument: argument) else {
      return nil
    }

    let discussion: String?
    let allValueDescriptions: [String: String]?
    switch argument.help.discussion {
    case .none:
      discussion = nil
      allValueDescriptions = nil
    case .staticText(let _discussion):
      discussion = _discussion
      allValueDescriptions = nil
    case .enumerated(let _discussion, let options):
      discussion = _discussion
      allValueDescriptions = options.allValueDescriptions
    }

    self.init(
      kind: kind,
      shouldDisplay: argument.help.visibility.base == .default,
      sectionTitle: argument.help.parentTitle.nonEmpty,
      isOptional: argument.help.options.contains(.isOptional),
      isRepeating: argument.help.options.contains(.isRepeating),
      parsingStrategy: ArgumentInfoV0.ParsingStrategyV0(argument: argument),
      names: argument.names.map(ArgumentInfoV0.NameInfoV0.init),
      preferredName: argument.names.preferredName.map(
        ArgumentInfoV0.NameInfoV0.init),
      valueName: argument.valueName,
      defaultValue: argument.help.defaultValue,
      allValueStrings: argument.help.allValueStrings,
      allValueDescriptions: allValueDescriptions,
      completionKind: ArgumentInfoV0.CompletionKindV0(
        completion: argument.completion),
      abstract: argument.help.abstract,
      discussion: discussion)
  }
}

extension ArgumentInfoV0.KindV0 {
  fileprivate init?(argument: ArgumentDefinition) {
    switch argument.kind {
    case .named:
      switch argument.update {
      case .nullary:
        self = .flag
      case .unary:
        self = .option
      case .optionalUnary:
        self = .option
      }
    case .positional:
      self = .positional
    case .default:
      return nil
    }
  }
}

extension ArgumentInfoV0.ParsingStrategyV0 {
  fileprivate init(argument: ArgumentDefinition) {
    switch argument.parsingStrategy {
    case .`default`:
      self = .default
    case .scanningForValue:
      self = .scanningForValue
    case .unconditional:
      self = .unconditional
    case .upToNextOption:
      self = .upToNextOption
    case .allRemainingInput:
      self = .allRemainingInput
    case .postTerminator:
      self = .postTerminator
    case .allUnrecognized:
      self = .allUnrecognized
    }
  }
}

extension ArgumentInfoV0.NameInfoV0 {
  fileprivate init(name: Name) {
    switch name {
    case .long(let n):
      self.init(kind: .long, name: n)
    case .short(let n, _):
      self.init(kind: .short, name: String(n))
    case .longWithSingleDash(let n):
      self.init(kind: .longWithSingleDash, name: n)
    }
  }
}

extension ArgumentInfoV0.CompletionKindV0 {
  fileprivate init?(completion: CompletionKind) {
    switch completion.kind {
    case .`default`:
      return nil
    case .list(let values):
      self = .list(values: values)
    case .file(let extensions):
      self = .file(extensions: extensions)
    case .directory:
      self = .directory
    case .shellCommand(let command):
      self = .shellCommand(command: command)
    case .custom(_):
      self = .custom
    case .customAsync(_):
      self = .customAsync
    case .customDeprecated(_):
      self = .customDeprecated
    }
  }
}

// MARK: - JSON

// These write what the tool info types' `Encodable` conformances do. Encoding
// through those needs an `Encoder`, whose many requirements a program would
// bind at every launch.

extension JSONValue {
  init(_ toolInfo: ToolInfoV0) {
    self = .object([
      "serializationVersion": .number(toolInfo.serializationVersion),
      "command": JSONValue(toolInfo.command),
    ])
  }

  private init(_ command: CommandInfoV0) {
    self = .object([
      "superCommands": command.superCommands.map(JSONValue.strings),
      "shouldDisplay": .bool(command.shouldDisplay),
      "commandName": .string(command.commandName),
      "aliases": command.aliases.map(JSONValue.strings),
      "abstract": command.abstract.map(JSONValue.string),
      "discussion": command.discussion.map(JSONValue.string),
      "defaultSubcommand": command.defaultSubcommand.map(JSONValue.string),
      "subcommands": command.subcommands.map { .array($0.map(JSONValue.init)) },
      "arguments": command.arguments.map { .array($0.map(JSONValue.init)) },
    ])
  }

  private init(_ argument: ArgumentInfoV0) {
    self = .object([
      "kind": .string(argument.kind.rawValue),
      "shouldDisplay": .bool(argument.shouldDisplay),
      "sectionTitle": argument.sectionTitle.map(JSONValue.string),
      "isOptional": .bool(argument.isOptional),
      "isRepeating": .bool(argument.isRepeating),
      "parsingStrategy": .string(argument.parsingStrategy.rawValue),
      "names": argument.names.map { .array($0.map(JSONValue.init)) },
      "preferredName": argument.preferredName.map(JSONValue.init),
      "valueName": argument.valueName.map(JSONValue.string),
      "defaultValue": argument.defaultValue.map(JSONValue.string),
      "allValues": argument.allValues.map(JSONValue.strings),
      "allValueDescriptions": argument.allValueDescriptions.map {
        .object($0.mapValues(JSONValue.string))
      },
      "completionKind": argument.completionKind.map(JSONValue.init),
      "abstract": argument.abstract.map(JSONValue.string),
      "discussion": argument.discussion.map(JSONValue.string),
    ])
  }

  private init(_ name: ArgumentInfoV0.NameInfoV0) {
    self = .object([
      "kind": .string(name.kind.rawValue),
      "name": .string(name.name),
    ])
  }

  private init(_ completionKind: ArgumentInfoV0.CompletionKindV0) {
    switch completionKind {
    case .list(let values):
      self = .object(["list": .object(["values": .strings(values)])])
    case .file(let extensions):
      self = .object(["file": .object(["extensions": .strings(extensions)])])
    case .shellCommand(let command):
      self = .object(["shellCommand": .object(["command": .string(command)])])
    default:
      // The cases without associated values.
      self = .object(["\(completionKind)": .object([:])])
    }
  }
}
