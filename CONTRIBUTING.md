# Contributing to Lens

Thanks for your interest in Lens! Bug reports, ideas, translations and pull requests are all
welcome. Please report issues and send pull requests to
[this repository](https://github.com/lecter255/spectacle), not to the original (archived)
Spectacle project.

Everyone taking part is expected to follow the [Code of Conduct](CODE_OF_CONDUCT.md). To report a
security problem, follow [SECURITY.md](SECURITY.md) instead of opening a public issue.

## Reporting a bug

1. Search the [existing issues](https://github.com/lecter255/spectacle/issues) first, and read the
   [troubleshooting section](README.md#troubleshooting) of the README.
2. Open a [bug report](https://github.com/lecter255/spectacle/issues/new/choose). The form asks for:
   1. your Lens version (hover over the menu bar icon),
   2. your macOS version,
   3. the app whose window misbehaved, and your display setup,
   4. anything from Lens in Console.app.
3. Screenshots or a short screen recording help a lot.

## Suggesting a feature

Lens aims to stay a small, keyboard-first window manager. Ideas that fit that goal are the most
likely to be picked up. Open a [feature request](https://github.com/lecter255/spectacle/issues/new/choose)
and describe the problem you want solved, not only the solution.

## Sending a pull request

1. Fork the repository and branch from `master`.
2. Keep each pull request to one change, and explain what it changes and why.
3. Add tests where they make sense. Tests are plain XCTest, in `SpectacleSpecs/`.
4. Run the tests:
   1. On a Mac: `xcodebuild -project Spectacle.xcodeproj -scheme Spectacle -destination 'platform=macOS' test`
   2. On macOS or Linux, without Xcode, for the window layout math only:
      `swift test --package-path SpectacleCore`
5. Make sure the GitHub Actions CI build passes. Each CI run also uploads an unsigned build of the
   app (under the run's **Artifacts**) that you can try on a Mac.

### Where things live

1. `Spectacle/Sources/` holds the app, written in Swift. The Xcode project and folders keep the
   name Spectacle from the original code; the built app is `Lens.app`.
2. `SpectacleCore/` is a Swift package with no macOS dependencies that holds the window layout
   logic. The app compiles it in directly.
3. `SpectacleSpecs/Sources/*WindowCalculationTests.swift` hold the layout test cases. SpectacleCore's
   tests replay every case in those files, so add new layout cases there, in the same
   `assertCalculation(window:action:equals:)` shape.

### Coding style

Match the surrounding code. Use two spaces for indentation, and keep user-facing text short and
plain.

## License

Lens is released under the [MIT License](LICENSE.md). By contributing, you agree that your
contributions are licensed under it, and that you have the right to submit them.
