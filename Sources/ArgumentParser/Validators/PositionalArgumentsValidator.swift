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

/// A validator for positional argument arrays.
///
/// For positional arguments to be valid, there must be at most one
/// positional array argument, and it must be the last positional argument
/// in the argument list. Any other configuration leads to ambiguity in
/// parsing the arguments.
///
/// An array with the `.postTerminator` parsing strategy is the exception:
/// it takes only the inputs after the `--` terminator, so it can appear
/// alongside other positional arguments, including another array, in any
/// order. At most one such array is allowed.
struct PositionalArgumentsValidator: ParsableArgumentsValidator {
  struct Error: ParsableArgumentsValidatorError, CustomStringConvertible {
    let repeatedPositionalArgument: String

    let positionalArgumentFollowingRepeated: String

    var description: String {
      """
      Can't have a positional argument \
      `\(positionalArgumentFollowingRepeated)` following an array of \
      positional arguments `\(repeatedPositionalArgument)`.
      """
    }

    var kind: ValidatorErrorKind { .failure }
  }

  static func validate(
    _ type: ParsableArguments.Type, parent: InputKey?
  ) -> ParsableArgumentsValidatorError? {
    let sets: [ArgumentSet] = Mirror(reflecting: type.init())
      .children
      .compactMap { child in
        guard
          let codingKey = child.label,
          let parsed = child.value as? ArgumentSetProvider
        else { return nil }

        let key = InputKey(name: codingKey, parent: parent)
        return parsed.argumentSet(for: key)
      }

    // Only one array can take what follows `--`.
    let postTerminators = sets.lazy.flatMap(\.content).filter {
      $0.isPositional && $0.parsingStrategy == .postTerminator
    }
    if let first = postTerminators.first,
      let second = postTerminators.dropFirst().first
    {
      // swift-format-ignore: NeverForceUnwrap
      return Error(
        repeatedPositionalArgument: first.help.keys.first!.name,
        positionalArgumentFollowingRepeated: second.help.keys.first!.name)
    }

    guard
      let repeatedPositional = sets.firstIndex(where: {
        $0.firstRepeatedPositionalArgument != nil
      })
    else { return nil }
    guard
      let positionalFollowingRepeated = sets[repeatedPositional...]
        .dropFirst()
        .first(where: { $0.firstPositionalArgument != nil })
    else { return nil }

    // swift-format-ignore: NeverForceUnwrap
    // We know these are non-nil because of the guard statements above.
    let firstRepeatedPositionalArgument: ArgumentDefinition = sets[
      repeatedPositional
    ].firstRepeatedPositionalArgument!
    // swift-format-ignore: NeverForceUnwrap
    let positionalFollowingRepeatedArgument: ArgumentDefinition =
      positionalFollowingRepeated.firstPositionalArgument!
    // swift-format-ignore: NeverForceUnwrap
    return Error(
      repeatedPositionalArgument: firstRepeatedPositionalArgument.help.keys
        .first!.name,
      positionalArgumentFollowingRepeated: positionalFollowingRepeatedArgument
        .help.keys.first!.name)
  }
}

extension ArgumentSet {
  // A `.postTerminator` array takes only what follows `--`, so it never
  // competes with the positionals before it, nor they with it.
  fileprivate var firstPositionalArgument: ArgumentDefinition? {
    content.first(where: {
      $0.isPositional && $0.parsingStrategy != .postTerminator
    })
  }

  fileprivate var firstRepeatedPositionalArgument: ArgumentDefinition? {
    content.first(where: {
      $0.isRepeatingPositional && $0.parsingStrategy != .postTerminator
    })
  }
}
