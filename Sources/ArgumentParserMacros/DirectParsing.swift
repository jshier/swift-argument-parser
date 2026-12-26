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

/// Generates the code that finds and sets the arguments of a command or option
/// group, so that launching a program and parsing its command line take less
/// time.
///
/// Add the macro to a structure that conforms to `ParsableArguments` or
/// `ParsableCommand`:
///
///     @DirectParsing
///     struct Repeat: ParsableCommand {
///       @Flag(help: "Include a counter with each repetition.")
///       var includeCounter = false
///
///       @Argument(help: "The phrase to repeat.")
///       var phrase: String
///     }
///
/// Without it, the library reflects an instance of the type to find its
/// arguments, defines them all, and then decodes another instance. With it, the
/// library sets the arguments of a single instance, and only defines the ones
/// on the command line. The results, error messages, and help are the same.
///
/// Each type is on its own: a command with the macro can have option groups
/// without it, and the other way around.
///
/// The structure needs the `init(from:)` that the compiler synthesizes: the
/// macro refuses one that's in the structure, but it can't see one in an
/// extension, which is never called. Values are set in the order of the
/// properties, also when a `CodingKeys` type has them in another. A wrapper
/// that `init()` replaces has to keep the names it was declared with. Names
/// that aren't literals, such as `.customLong(prefix + "-name")`, and the names
/// of `EnumerableFlag` types work, but aren't known before the program runs, so
/// those arguments are defined when an option isn't one with a known name.
@attached(
  member, names: named(_propertyCount), named(_propertyIndex),
  named(_visitProperty))
public macro DirectParsing() =
  #externalMacro(
    module: "ArgumentParserMacrosPlugin", type: "DirectParsingMacro")
#endif
