import AppKit

/// Finds the screen a window is on and, for the next and previous display actions, the screen it
/// should move to. The selection logic lives in SpectacleCore (`ScreenSelection`), where it is
/// tested on its own; this class maps `NSScreen` objects to and from the frames it works with.
///
/// Not final so the specs can replace it with a fake.
@objc(SpectacleScreenDetector)
class SpectacleScreenDetector: NSObject {
  func screen(
    withAction action: String,
    frontmostWindowElement: SpectacleAccessibilityElement?,
    screens: [NSScreen],
    mainScreen: NSScreen?
  ) -> SpectacleScreenDetectionResult? {
    let screenFrames = screens.map { Rect($0.frame) }
    // Accessibility coordinates are relative to the top left of the primary screen (the one with the
    // menu bar), which is always the first in NSScreen.screens.
    let primaryScreenHeight = Double(NSScreen.screens.first?.frame.size.height ?? 0)
    let fallbackIndex = mainScreen.flatMap { screens.firstIndex(of: $0) }
    let sourceIndex = ScreenSelection.screenIndex(
      containing: Rect(frontmostWindowElement?.rectOfElement() ?? .zero),
      screens: screenFrames,
      primaryScreenHeight: primaryScreenHeight,
      fallback: fallbackIndex)
    let sourceScreen = sourceIndex.map { screens[$0] } ?? mainScreen
    var destinationScreen = sourceScreen
    let next = action == WindowAction.nextDisplay.rawValue
    if next || action == WindowAction.previousDisplay.rawValue {
      destinationScreen = sourceIndex
        .flatMap { ScreenSelection.adjacentScreenIndex(to: $0, in: screenFrames, direction: next ? .next : .previous) }
        .map { screens[$0] }
    }
    return SpectacleScreenDetectionResult(sourceScreen: sourceScreen, destinationScreen: destinationScreen)
  }
}
