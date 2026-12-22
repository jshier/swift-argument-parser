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

/// Returns the name of the given type, without its module's.
///
/// This is the same string as `String(describing:)`'s, which first checks
/// whether the metatype conforms to several protocols. It never does, and the
/// first time a process asks, the runtime searches every loaded image to find
/// that out.
func unqualifiedName(of type: Any.Type) -> String {
  _typeName(type, qualified: false)
}

#if compiler(>=6.2)
/// Designates a type as having a sendable metatype.
@_marker public protocol _SendableMetatype: SendableMetatype {}
#else
@_marker public protocol _SendableMetatype {}
#endif
