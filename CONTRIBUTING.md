By submitting a pull request, you represent that you have the right to license
your contribution to Apple and the community, and agree by submitting the patch
that your contributions are licensed under the [Swift
license](https://swift.org/LICENSE.txt).

---

The examples, tools, and tests parse types without the `DirectParsing` macro,
which needs a package trait with Swift 6.1 and later:

    swift test --traits DynamicParsing                 # the library's tests
    swift test --traits MacroTests                     # and the macro's
    swift test --traits Foundation,MacroTests          # and what Foundation adds
    swift test --package-path Tests/WithoutTraits      # the library as clients get it

Before submitting the pull request, please make sure you have tested your
changes and that they follow the Swift project [guidelines for contributing
code](https://swift.org/contributing/#contributing-code).
