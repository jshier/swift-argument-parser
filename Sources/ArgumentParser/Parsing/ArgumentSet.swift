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

/// A nested tree of argument definitions.
///
/// The main reason for having a nested representation is to build help output.
/// For output like:
///
///     Usage: mytool [-v | -f] <input> <output>
///
/// The `-v | -f` part is one *set* that’s optional, `<input> <output>` is
/// another. Both of these can then be combined into a third set.
///
/// Not a collection itself: a conformance of ours to `Collection` names some 50
/// symbols of the standard library, each of which a program looks up when it's
/// launched.
struct ArgumentSet {
  var content: [ArgumentDefinition] = []

  /// What making the definitions needs besides them, if anything.
  var context: ArgumentSetContext?

  init<S: Sequence>(_ arguments: S) where S.Element == ArgumentDefinition {
    self.content = Array(arguments)
  }

  init() {}

  init(sets: [ArgumentSet]) {
    self.init(sets.flatMap(\.content))
  }

  mutating func append(_ arg: ArgumentDefinition) {
    content.append(arg)
  }

  mutating func append(contentsOf arguments: [ArgumentDefinition]) {
    content.append(contentsOf: arguments)
  }
}

extension ArgumentSet: CustomDebugStringConvertible {
  var debugDescription: String {
    content
      .map { $0.debugDescription }
      .joined(separator: " / ")
  }
}

// MARK: Flag

extension ArgumentSet {
  /// Appends a definition for a single Boolean flag.
  mutating func appendFlag(
    key: InputKey, name: NameSpecification, default initialValue: Bool?,
    help: ArgumentHelp?
  ) {
    append(
      ArgumentDefinition(
        kind: .name(key: key, specification: name),
        help: ArgumentDefinition.Help(
          // The flag is required if initialValue is `nil`, otherwise it's
          // optional
          options: initialValue != nil ? .isOptional : .none,
          help: help,
          defaultValue: initialValue == true ? .text("true") : nil,
          key: key,
          isComposite: false),
        update: .nullary({ (origin, name, values) in
          values.set(true, forKey: key, inputOrigin: origin)
        }),
        initial: initialValue.map { .value($0) } ?? .unset))
  }

  static func updateFlag<Value: Equatable>(
    key: InputKey, value: Value, origin: InputOrigin,
    values: inout ParsedValues, exclusivity: FlagExclusivity
  ) throws {
    guard let previous = values.element(forKey: key),
      !previous.inputOrigin.isEmpty
    else {
      values.set(value, forKey: key, inputOrigin: origin)
      return
    }

    // This value has already been set.
    switch exclusivity.base {
    case .exclusive:
      if (previous.value as? Value) == value {
        // setting the value again will consume the argument
        values.set(value, forKey: key, inputOrigin: origin)
      } else {
        throw ParserError.duplicateExclusiveValues(
          previous: previous.inputOrigin, duplicate: origin,
          originalInput: values.originalInput)
      }
    case .chooseFirst:
      values.addOrigin(origin, forKey: key)
    case .chooseLast:
      values.set(value, forKey: key, inputOrigin: origin)
    }
  }

  /// Appends the definitions for a pair of inverted Boolean flags.
  mutating func appendFlag(
    key: InputKey,
    name: NameSpecification,
    default initialValue: Bool?,
    required: Bool,
    inversion: FlagInversion,
    exclusivity: FlagExclusivity,
    help: ArgumentHelp?
  ) {
    let (enableNames, disableNames) = inversion.enableDisableNamePair(
      for: key, name: name)
    let initialValueNames = initialValue.map {
      $0 ? enableNames : disableNames
    }

    append(
      ArgumentDefinition(
        kind: .named(enableNames),
        help: ArgumentDefinition.Help(
          options: required ? .none : .isOptional,
          help: help,
          defaultValue: initialValueNames?.first.map {
            .text($0.synopsisString)
          },
          key: key,
          isComposite: true),
        update: .nullary({ (origin, name, values) in
          try ArgumentSet.updateFlag(
            key: key, value: true, origin: origin, values: &values,
            exclusivity: exclusivity)
        }),
        initial: initialValue.map { .value($0) } ?? .unset))
    append(
      ArgumentDefinition(
        kind: .named(disableNames),
        help: ArgumentDefinition.Help(
          options: .isOptional, help: help, key: key, isComposite: false),
        update: .nullary({ (origin, name, values) in
          try ArgumentSet.updateFlag(
            key: key, value: false, origin: origin, values: &values,
            exclusivity: exclusivity)
        })))
  }

  /// Appends a definition for an incrementing integer flag.
  mutating func appendCounter(
    key: InputKey, name: NameSpecification, help: ArgumentHelp?
  ) {
    append(
      ArgumentDefinition(
        kind: .name(key: key, specification: name),
        help: ArgumentDefinition.Help(
          options: .init(isOptional: true, isRepeating: true), help: help,
          key: key, isComposite: false),
        update: .nullary({ (origin, name, values) in
          guard let a = values.element(forKey: key)?.value, let b = a as? Int
          else {
            throw ParserError.invalidState
          }
          values.set(b + 1, forKey: key, inputOrigin: origin)
        }),
        initial: .value(0)))
  }
}

extension ArgumentSet {
  /// `true` if this set contains any array arguments that are declared with
  /// `.unconditionalRemaining`.
  var includesPassthroughArguments: Bool {
    content.contains(where: {
      $0.isRepeatingPositional && $0.parsingStrategy == .allRemainingInput
    })
  }

  /// `true` if this set contains any array arguments that are declared with
  /// `.allUnrecognized`.
  var includesAllUnrecognizedArgument: Bool {
    content.contains(where: {
      $0.isRepeatingPositional && $0.parsingStrategy == .allUnrecognized
    })
  }
}

extension ArgumentSet {
  /// Returns the position of the first argument with the given name.
  func position(ofName name: Name) -> Int? {
    content.indices.first(where: { index in
      guard case .named(let names) = content[index].kind else { return false }
      return names.contains(where: { $0.matches(name) })
    })
  }

  /// Find an `ArgumentDefinition` that matches the given `ParsedArgument`.
  ///
  /// - Parameter parsed: The argument from the command line
  ///
  /// - Returns: The matching definition.
  func first(
    matching parsed: ParsedArgument
  ) -> ArgumentDefinition? {
    position(ofName: parsed.name).map { content[$0] }
  }

  func firstPositional(
    withKey key: InputKey
  ) -> ArgumentDefinition? {
    content.first(where: { $0.help.key == key })
  }

  func positional(
    at index: Int
  ) -> ArgumentDefinition? {
    let positionals = content.filter { $0.isPositional }
    guard positionals.count > index else { return nil }
    return positionals[index]
  }
}

/// The argument sets of the commands that one parse has looked at.
///
/// Making a command's argument set initializes and reflects the command, which
/// is most of the work of a parse, so each is made at most once. Sets don't
/// outlive a parse: a property's default value can differ from one to the next.
final class ArgumentSetCache {
  private var sets: [(command: ParsableCommand.Type, set: ArgumentSet)] = []

  func argumentSet(for command: ParsableCommand.Type) -> ArgumentSet {
    if let entry = sets.first(where: { $0.command == command }) {
      return entry.set
    }
    var set = ArgumentSet()
    if command._handsOverProperties {
      set.context = ArgumentSetContext()
      set.context?.defersDefinitions = true
    }
    set.append(definitionsOf: command, parent: nil)
    sets.append((command, set))
    return set
  }
}

/// A parser for a given input and set of arguments defined by the given
/// command.
///
/// This parser will consume only the arguments that it understands. If any
/// arguments are declared to capture all remaining input, or a subcommand
/// is configured as such, parsing stops on the first positional argument or
/// unrecognized dash-prefixed argument.
struct LenientParser {
  let commandNode: Tree<ParsableCommand.Type>
  let argumentSets: ArgumentSetCache
  let argumentSet: ArgumentSet
  var inputArguments: SplitArguments

  /// The deferred definitions that have been made, and the positions of the
  /// arguments they define.
  private var made: [ArgumentDefinition] = []
  private var madePositions: [Int] = []

  /// The number of names looked up so far.
  private var lookupCount = 0

  /// The positions of the arguments in `argumentSet` by name, made once enough
  /// names have been looked up for that to pay off.
  private var positionsByName: [Name: Int]?

  init(
    _ commandNode: Tree<ParsableCommand.Type>, argumentSets: ArgumentSetCache,
    _ split: SplitArguments
  ) {
    self.commandNode = commandNode
    self.argumentSets = argumentSets
    self.argumentSet = argumentSets.argumentSet(for: commandNode.element)
    self.inputArguments = split
  }

  var defaultCapturesForPassthrough: Bool {
    commandNode.configuration.defaultSubcommand.map {
      argumentSets.argumentSet(for: $0).includesPassthroughArguments
    } ?? false
  }

  /// Returns the position of the argument that the given input names.
  ///
  /// The deferred arguments of `argumentSet` come after its others.
  mutating func position(matching parsed: ParsedArgument) -> Int? {
    if let positionsByName { return positionsByName[parsed.name.nameToMatch] }
    lookupCount += 1
    let deferred = argumentSet.context?.deferred ?? []
    if lookupCount > 16, argumentSet.content.count + deferred.count > 8 {
      var positions: [Name: Int] = [:]
      positions.reserveCapacity(argumentSet.content.count + deferred.count)
      for (position, argument) in argumentSet.content.enumerated() {
        for name in argument.names where positions[name.nameToMatch] == nil {
          positions[name.nameToMatch] = position
        }
      }
      for (index, argument) in deferred.enumerated() {
        for name in argument.names {
          // The first argument with a name has it.
          if let position = positions[name],
            position >= argumentSet.content.count
              || position < argument.position
          {
            continue
          }
          positions[name] = argumentSet.content.count + index
        }
      }
      positionsByName = positions
    }

    let position = argumentSet.position(ofName: parsed.name)
    if let index = deferred.firstIndex(where: { $0.matches(parsed.name) }),
      deferred[index].position <= position ?? .max
    {
      return argumentSet.content.count + index
    }
    return position
  }

  /// Returns the argument at the given position, making its definition and
  /// setting its initial value if that was deferred.
  private mutating func argument(
    at position: Int, _ result: inout ParsedValues
  ) -> ArgumentDefinition {
    guard position >= argumentSet.content.count,
      let context = argumentSet.context
    else { return argumentSet.content[position] }
    if let index = madePositions.firstIndex(of: position) {
      return made[index]
    }
    let definition = context.deferred[position - argumentSet.content.count]
      .makeDefinition()
    definition.setInitialValue(origin: InputOrigin(), into: &result)
    made.append(definition)
    madePositions.append(position)
    return definition
  }

  /// Whether any of the remaining input names one of this parser's arguments.
  private mutating func hasRemainingMatch() -> Bool {
    for element in inputArguments.elements {
      if case .option(let parsed) = element.value,
        position(matching: parsed) != nil
      {
        return true
      }
    }
    return false
  }

  func errorForMissingValue(
    _ originElement: InputOrigin.Element,
    _ parsed: ParsedArgument
  ) -> ParserError {
    if case .argumentIndex(let index) = originElement,
      index.subIndex != .complete,
      let originalInput =
        inputArguments
        .originalInput(at: .argumentIndex(index.completeIndex))
    {
      let completeName = Name(originalInput[...])
      return ParserError.missingValueOrUnknownCompositeOption(
        InputOrigin(element: originElement), parsed.name, completeName)
    } else {
      return ParserError.missingValueForOption(
        InputOrigin(element: originElement), parsed.name)
    }
  }

  mutating func parseValue(
    _ argument: ArgumentDefinition,
    _ parsed: ParsedArgument,
    _ originElement: InputOrigin.Element,
    _ update: ArgumentDefinition.Update.Unary,
    _ result: inout ParsedValues,
    _ usedOrigins: inout InputOrigin
  ) throws {
    let origin = InputOrigin(element: originElement)
    switch argument.parsingStrategy {
    case .default:
      // We need a value for this option.
      if let value = parsed.value {
        // This was `--foo=bar` style:
        try update(origin, parsed.name, value, &result)
        usedOrigins.formUnion(origin)
      } else if argument.allowsJoinedValue,
        let (origin2, value) = inputArguments.extractJoinedElement(
          at: originElement)
      {
        // Found a joined argument
        let origins = origin.inserting(origin2)
        try update(origins, parsed.name, String(value), &result)
        usedOrigins.formUnion(origins)
      } else if let (origin2, value) = inputArguments.popNextElementIfValue(
        after: originElement)
      {
        // Use `popNextElementIfValue(after:)` to handle cases where short option
        // labels are combined
        let origins = origin.inserting(origin2)
        try update(origins, parsed.name, value, &result)
        usedOrigins.formUnion(origins)
      } else {
        throw errorForMissingValue(originElement, parsed)
      }

    case .scanningForValue:
      // We need a value for this option.
      if let value = parsed.value {
        // This was `--foo=bar` style:
        try update(origin, parsed.name, value, &result)
        usedOrigins.formUnion(origin)
      } else if argument.allowsJoinedValue,
        let (origin2, value) = inputArguments.extractJoinedElement(
          at: originElement)
      {
        // Found a joined argument
        let origins = origin.inserting(origin2)
        try update(origins, parsed.name, String(value), &result)
        usedOrigins.formUnion(origins)
      } else if let (origin2, value) = inputArguments.popNextValue(
        after: originElement)
      {
        // Use `popNext(after:)` to handle cases where short option
        // labels are combined
        let origins = origin.inserting(origin2)
        try update(origins, parsed.name, value, &result)
        usedOrigins.formUnion(origins)
      } else if let (_, element) = inputArguments.peekNext(),
        !element.isTerminator,
        case .option(let nextParsed) = element.value,
        position(matching: nextParsed) == nil,
        nextParsed.value != nil,
        let (actualOrigin, value) = inputArguments.popNextElementAsValue(
          after: originElement)
      {
        // For default-as-flag options with scanningForValue, try consuming option-like
        // strings as values only if they are unrecognized options with explicit values (e.g., "--somearg=value")
        let origins = origin.inserting(actualOrigin)
        try update(origins, parsed.name, value, &result)
        usedOrigins.formUnion(origins)
      } else {
        throw errorForMissingValue(originElement, parsed)
      }

    case .unconditional:
      // Use an attached value if it exists...
      if let value = parsed.value {
        // This was `--foo=bar` style:
        try update(origin, parsed.name, value, &result)
        usedOrigins.formUnion(origin)
      } else if argument.allowsJoinedValue,
        let (origin2, value) = inputArguments.extractJoinedElement(
          at: originElement)
      {
        // Found a joined argument
        let origins = origin.inserting(origin2)
        try update(origins, parsed.name, String(value), &result)
        usedOrigins.formUnion(origins)
      } else if let (origin2, value) = inputArguments.popNextElementAsValue(
        after: originElement)
      {
        // Only consume if there's no terminator between option and value
        let origins = origin.inserting(origin2)
        try update(origins, parsed.name, value, &result)
        usedOrigins.formUnion(origins)
      } else {
        throw errorForMissingValue(originElement, parsed)
      }

    case .allRemainingInput:
      // Reset initial value with the found input origins:
      argument.setInitialValue(origin: origin, into: &result)

      // Use an attached value if it exists...
      if let value = parsed.value {
        // This was `--foo=bar` style:
        try update(origin, parsed.name, value, &result)
        usedOrigins.formUnion(origin)
      } else if argument.allowsJoinedValue,
        let (origin2, value) = inputArguments.extractJoinedElement(
          at: originElement)
      {
        // Found a joined argument
        let origins = origin.inserting(origin2)
        try update(origins, parsed.name, String(value), &result)
        usedOrigins.formUnion(origins)
        inputArguments.removeAll(in: usedOrigins)
      }

      // ...and then consume the rest of the arguments
      while let (origin2, value) = inputArguments.popNextElementAsValue(
        after: originElement)
      {
        let origins = origin.inserting(origin2)
        try update(origins, parsed.name, value, &result)
        usedOrigins.formUnion(origins)
      }

    case .upToNextOption:
      // Use an attached value if it exists...
      var foundAttachedValue = false
      if let value = parsed.value {
        // This was `--foo=bar` style:
        try update(origin, parsed.name, value, &result)
        usedOrigins.formUnion(origin)
        foundAttachedValue = true
      } else if argument.allowsJoinedValue,
        let (origin2, value) = inputArguments.extractJoinedElement(
          at: originElement)
      {
        // Found a joined argument
        let origins = origin.inserting(origin2)
        try update(origins, parsed.name, String(value), &result)
        usedOrigins.formUnion(origins)
        inputArguments.removeAll(in: usedOrigins)
        foundAttachedValue = true
      }

      // Clear out the initial origin first, since it can include
      // the exploded elements of an options group (see issue #327).
      usedOrigins.formUnion(origin)
      inputArguments.removeAll(in: origin)

      // Fix incorrect error message
      // for @Option array without values (see issue #434).
      guard let first = inputArguments.elements.first,
        first.isValue
      else {
        // No independent values to be found, which is an error if there was
        // no `--foo=bar`-style value already found.
        if foundAttachedValue {
          break
        } else {
          throw errorForMissingValue(originElement, parsed)
        }
      }

      // ...and then consume the arguments until hitting an option
      while let (origin2, value) = inputArguments.popNextElementIfValue() {
        let origins = origin.inserting(origin2)
        try update(origins, parsed.name, value, &result)
        usedOrigins.formUnion(origins)
      }

    case .postTerminator, .allUnrecognized:
      // These parsing kinds are for arguments only.
      throw ParserError.invalidState
    }
  }

  mutating func parseOptionalUnaryValue(
    _ argument: ArgumentDefinition,
    _ parsed: ParsedArgument,
    _ originElement: InputOrigin.Element,
    _ nullaryHandler: ArgumentDefinition.Update.Nullary,
    _ unaryHandler: ArgumentDefinition.Update.Unary,
    _ result: inout ParsedValues,
    _ usedOrigins: inout InputOrigin
  ) throws {
    // For default-as-flag options with .scanningForValue, check if the next element
    // is a recognized option and fall back to flag behavior if so
    if case .scanningForValue = argument.parsingStrategy,
      let (_, element) = inputArguments.peekNext(),
      !element.isTerminator,
      case .option(let nextParsed) = element.value,
      position(matching: nextParsed) != nil
    {
      // Fall back to flag behavior when the next element is a recognized option
      let origin = InputOrigin(element: originElement)
      try nullaryHandler(origin, parsed.name, &result)
      usedOrigins.formUnion(origin)
      return
    }

    do {
      // Try to parse as a unary value first using the main parseValue logic
      try parseValue(
        argument,
        parsed,
        originElement,
        unaryHandler,
        &result,
        &usedOrigins
      )
    } catch let error as ParserError {
      switch error {
      case .missingValueForOption, .missingValueOrUnknownCompositeOption:
        // Fall back to flag behavior when no value is available
        let origin = InputOrigin(element: originElement)
        try nullaryHandler(origin, parsed.name, &result)
        usedOrigins.formUnion(origin)
      case .unknownOption, .unableToParseValue:
        // Fall back to flag behavior when parseValue fails to find a suitable value
        // This handles cases where potential values like "--somearg=value" are rejected
        // because they look like unknown options, or when transform functions fail
        let origin = InputOrigin(element: originElement)
        try nullaryHandler(origin, parsed.name, &result)
        usedOrigins.formUnion(origin)
      default:
        // Re-throw other parser errors
        throw error
      }
    }
  }

  mutating func parsePositionalValues(
    from unusedInput: SplitArguments,
    into result: inout ParsedValues
  ) throws {
    var endOfInput = unusedInput.elements.endIndex

    // If this argument set includes a definition that should collect all the
    // post-terminator inputs, capture them before trying to fill other
    // `@Argument` definitions.
    if let postTerminatorArg = argumentSet.content.first(where: { def in
      def.isRepeatingPositional && def.parsingStrategy == .postTerminator
    }),
      case .unary(let update) = postTerminatorArg.update,
      let terminatorIndex = unusedInput.elements.firstIndex(
        where: \.isTerminator)
    {
      for input in unusedInput.elements[(terminatorIndex + 1)...] {
        // swift-format-ignore: NeverForceUnwrap
        // Everything post-terminator is a value, force-unwrapping here is safe:
        let value = input.value.valueString!
        try update(
          InputOrigin(argumentIndex: input.index), nil, value, &result)
      }

      endOfInput = terminatorIndex
    }

    // Create a stack out of the remaining unused inputs that aren't "partial"
    // arguments (i.e. the individual components of a `-vix` grouped short
    // option input).
    var argumentStack = unusedInput.elements[..<endOfInput].filter {
      $0.index.subIndex == .complete
    }[...]
    guard !argumentStack.isEmpty else { return }

    /// Pops arguments off the stack until the next valid value.
    ///
    /// Skips over dash-prefixed inputs unless `unconditional` is `true`.
    func next(unconditional: Bool) -> SplitArguments.Element? {
      while let arg = argumentStack.popFirst() {
        if arg.isValue || unconditional {
          return arg
        }
      }

      return nil
    }

    // For all positional arguments, consume one or more inputs.
    var usedOrigins = InputOrigin()
    ArgumentLoop: for argumentDefinition in argumentSet.content {
      guard case .positional = argumentDefinition.kind else { continue }
      switch argumentDefinition.parsingStrategy {
      case .default, .allRemainingInput:
        break
      default:
        continue ArgumentLoop
      }
      guard case .unary(let update) = argumentDefinition.update else {
        preconditionFailure("Shouldn't see a nullary positional argument.")
      }
      let allowOptionsAsInput =
        argumentDefinition.parsingStrategy == .allRemainingInput

      repeat {
        guard let arg = next(unconditional: allowOptionsAsInput) else {
          break ArgumentLoop
        }
        let origin: InputOrigin.Element = .argumentIndex(arg.index)
        // swift-format-ignore: NeverForceUnwrap
        // FIXME: I dont actually know why this is safe
        let value = unusedInput.originalInput(at: origin)!
        try update(InputOrigin(element: origin), nil, value, &result)
        usedOrigins.insert(origin)
      } while argumentDefinition.isRepeatingPositional
    }

    // If there's an `.allUnrecognized` argument array, collect leftover args.
    if let allUnrecognizedArg = argumentSet.content.first(where: { def in
      def.isRepeatingPositional && def.parsingStrategy == .allUnrecognized
    }),
      case .unary(let update) = allUnrecognizedArg.update
    {
      result.capturedUnrecognizedArguments = SplitArguments(
        _elements: Array(argumentStack),
        originalInput: [])
      while let arg = argumentStack.popFirst() {
        let origin: InputOrigin.Element = .argumentIndex(arg.index)
        // swift-format-ignore: NeverForceUnwrap
        // FIXME: I dont actually know why this is safe
        let value = unusedInput.originalInput(at: origin)!
        try update(InputOrigin(element: origin), nil, value, &result)
      }
    }
  }

  mutating func parse() throws -> ParsedValues {
    let originalInput = inputArguments
    defer { inputArguments = originalInput }

    // If this argument set includes a positional argument that unconditionally
    // captures all remaining input, or the default subcommand's does, we use a
    // different behavior, where we shortcut out at the first sign of a
    // positional argument or unrecognized option/flag label.
    let includesPassthroughArguments = argumentSet.includesPassthroughArguments

    // Whether a subcommand captures all remaining input takes making its
    // argument set. It only matters while there's something left that this
    // command would parse, so look for that first.
    let subcommands = commandNode.subcommands
    let consultsSubcommands =
      !subcommands.isEmpty
      || commandNode.configuration.defaultSubcommand != nil
    var knowsMatchRemains = false

    var result = ParsedValues(originalInput: inputArguments.originalInput)
    var allUsedOrigins = InputOrigin()

    result.setInitialValues(of: argumentSet)

    // Loop over all arguments:
    ArgumentLoop: while let (origin, next) = inputArguments.popNext() {
      var usedOrigins = InputOrigin()
      defer {
        inputArguments.removeAll(in: usedOrigins)
        allUsedOrigins.formUnion(usedOrigins)
      }

      switch next.value {
      case .value(let argument):
        if consultsSubcommands {
          if !knowsMatchRemains {
            guard hasRemainingMatch() else { break ArgumentLoop }
            knowsMatchRemains = true
          }

          // Special handling for matching subcommand names. We generally want
          // parsing to skip over unrecognized input, but if the current
          // command or the matched subcommand captures all remaining input,
          // then we want to break out of parsing at this point.
          if let matchedSubcommand = subcommands.first(where: {
            $0.isNamed(argument)
          }) {
            if argumentSets.argumentSet(for: matchedSubcommand.element)
              .includesPassthroughArguments
            {
              break ArgumentLoop
            } else if includesPassthroughArguments,
              !defaultCapturesForPassthrough
            {
              break ArgumentLoop
            }
            continue ArgumentLoop
          }
        }

        // If we're capturing all, the first positional value represents the
        // start of positional input.
        if includesPassthroughArguments || defaultCapturesForPassthrough {
          break ArgumentLoop
        }
        // We'll parse positional values later.
        break
      case .option(let parsed):
        // Look for an argument that matches this `--option` or `-o`-style
        // input. If we can't find one, just move on to the next input. We
        // defer catching leftover arguments until we've fully extracted all
        // the information for the selected command.
        guard let position = position(matching: parsed) else {
          if consultsSubcommands, !knowsMatchRemains {
            guard hasRemainingMatch() else { break ArgumentLoop }
            knowsMatchRemains = true
          }

          // If we're capturing all, an unrecognized option/flag is the start
          // of positional input. However, the first time we see an option
          // pack (like `-fi`) it looks like a long name with a single-dash
          // prefix, which may not match an argument even if its subcomponents
          // will match.
          if includesPassthroughArguments || defaultCapturesForPassthrough,
            parsed.subarguments.isEmpty
          {
            break ArgumentLoop
          }

          // Otherwise, continue parsing. This option/flag may get picked up
          // by a child command.
          continue
        }
        let argument = argument(at: position, &result)

        switch argument.update {
        case .nullary(let update):
          // We don't expect a value for this option.
          if let value = parsed.value {
            throw ParserError.unexpectedValueForOption(
              origin, parsed.name, value)
          }
          _ = try update(InputOrigin(element: origin), parsed.name, &result)
          usedOrigins.insert(origin)
        case .unary(let update):
          try parseValue(
            argument, parsed, origin, update, &result, &usedOrigins)
        case .optionalUnary(let nullaryHandler, let unaryHandler):
          // Hybrid behavior: try to find a value, fall back to flag behavior
          // For default-as-flag options, we need special handling in scanningForValue
          try parseOptionalUnaryValue(
            argument, parsed, origin, nullaryHandler, unaryHandler,
            &result, &usedOrigins)
        }
      case .terminator:
        // Ignore the terminator, it might get picked up as a positional value later.
        break
      }
    }

    // We have parsed all non-positional values at this point.
    // Next: parse / consume the positional values.
    var unusedArguments = originalInput
    unusedArguments.removeAll(in: allUsedOrigins)
    try parsePositionalValues(from: unusedArguments, into: &result)

    return result
  }
}
