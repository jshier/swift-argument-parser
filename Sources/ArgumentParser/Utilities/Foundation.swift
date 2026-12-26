//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Argument Parser open source project
//
// Copyright (c) 2025 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
//===----------------------------------------------------------------------===//

#if Foundation
#if canImport(FoundationEssentials)
internal import FoundationEssentials
#else
internal import Foundation
#endif
#endif

extension Error {
  func describe() -> String {
    #if Foundation
    if let description = (self as? LocalizedError)?.errorDescription {
      return description
    }
    #if !canImport(FoundationEssentials)
    if Swift.type(of: self) is NSError.Type {
      return self.localizedDescription
    }
    #endif
    #endif
    return String(describing: self)
  }
}
