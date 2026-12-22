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

final class Tree<Element> {
  var element: Element
  weak var parent: Tree?
  var children: [Tree]

  /// What a node that holds a command has read from it, since both of these
  /// are often computed anew each time.
  private var cachedCommand: CachedCommand?

  var isRoot: Bool { parent == nil }
  var isLeaf: Bool { children.isEmpty }
  var hasChildren: Bool { !isLeaf }

  init(_ element: Element) {
    self.element = element
    self.parent = nil
    self.children = []
  }

  func addChild(_ tree: Tree) {
    children.append(tree)
    tree.parent = self
  }
}

/// A class, so that a tree node that doesn't hold a command stays small.
private final class CachedCommand {
  let configuration: CommandConfiguration
  let name: String

  init(_ command: ParsableCommand.Type) {
    self.configuration = command.configuration
    self.name = command._commandName
  }
}

extension Tree: Hashable {
  static func == (lhs: Tree<Element>, rhs: Tree<Element>) -> Bool {
    lhs === rhs
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine(ObjectIdentifier(self))
  }
}

extension Tree {
  /// Returns a path of tree nodes that traverses from this node to the first
  /// node (breadth-first) that matches the given predicate.
  func path(toFirstWhere predicate: (Element) -> Bool) -> [Tree] {
    var visited: Set<Tree> = []
    var toVisit: [Tree] = [self]
    var currentIndex = 0

    // For each node, the neighbor that is most efficiently used to reach
    // that node.
    var cameFrom: [Tree: Tree] = [:]

    while let current = toVisit[currentIndex...].first {
      currentIndex += 1
      if predicate(current.element) {
        // Reconstruct the path from `self` to `current`.
        return sequence(first: current, next: { cameFrom[$0] }).reversed()
      }
      visited.insert(current)

      for child in current.children where !visited.contains(child) {
        if !toVisit.contains(child) {
          toVisit.append(child)
        }

        // Coming from `current` is the best path to `neighbor`.
        cameFrom[child] = current
      }
    }

    // Didn't find a path!
    return []
  }
}

extension Tree where Element == ParsableCommand.Type {
  func path(to element: Element) -> [Element] {
    path(toFirstWhere: { $0 == element }).map { $0.element }
  }

  func firstChild(equalTo element: Element) -> Tree? {
    children.first(where: { $0.element == element })
  }

  private var command: CachedCommand {
    if let cachedCommand { return cachedCommand }
    let command = CachedCommand(element)
    cachedCommand = command
    return command
  }

  /// The configuration of this node's command.
  var configuration: CommandConfiguration { command.configuration }

  /// The name of this node's command.
  var commandName: String { command.name }

  /// The nodes of the subcommands that this node's command declares, without
  /// the built-in `help`.
  var subcommands: [Tree] {
    guard children.last?.element == HelpCommand.self else { return children }
    return children.dropLast()
  }

  /// Whether this node's command has the given name or alias.
  func isNamed(_ name: String) -> Bool {
    commandName == name || configuration.aliases.contains(name)
  }

  func firstChild(withName name: String) -> Tree? {
    children.first(where: { $0.isNamed(name) })
  }

  /// Whether this node or one below it holds the given command.
  func contains(_ command: ParsableCommand.Type) -> Bool {
    element == command || children.contains(where: { $0.contains(command) })
  }

  convenience init(root command: ParsableCommand.Type) throws {
    self.init(command)
    for subcommand in configuration.subcommands {
      if subcommand == command {
        throw InitializationError.recursiveSubcommand(subcommand)
      }
      let child = try Tree(root: subcommand)
      // We don't allow an alias that has the same name as the command itself.
      let aliases = child.configuration.aliases
      if !aliases.isEmpty, aliases.contains(child.commandName) {
        throw InitializationError.aliasMatchingCommand(subcommand)
      }
      addChild(child)
    }
  }

  enum InitializationError: Error {
    case recursiveSubcommand(ParsableCommand.Type)
    case aliasMatchingCommand(ParsableCommand.Type)
  }
}
