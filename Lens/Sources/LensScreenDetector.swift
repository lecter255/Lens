import AppKit

/// Finds the screen a window is on and, for the next and previous display actions, the screen it
/// should move to. The selection logic lives in LensCore (`ScreenSelection`), where it is
/// tested on its own; this class maps `NSScreen` objects to and from the frames it works with.
///
/// Not final so the specs can replace it with a fake.
@objc(LensScreenDetector)
class LensScreenDetector: NSObject {
  /// `windowRect` is the window's frame in accessibility coordinates.
  func screen(
    withAction action: String,
    windowRect: CGRect,
    screens: [NSScreen],
    mainScreen: NSScreen?
  ) -> LensScreenDetectionResult? {
    let screenFrames = screens.map { Rect($0.frame) }
    let fallbackIndex = mainScreen.flatMap { screens.firstIndex(of: $0) }
    let sourceIndex = ScreenSelection.screenIndex(
      containing: Rect(windowRect),
      screens: screenFrames,
      primaryScreenHeight: Double(LensScreenGeometry.primaryScreenHeight(of: screens)),
      fallback: fallbackIndex)
    let sourceScreen = sourceIndex.map { screens[$0] } ?? mainScreen
    var destinationScreen = sourceScreen
    let next = action == WindowAction.nextDisplay.rawValue
    if next || action == WindowAction.previousDisplay.rawValue {
      destinationScreen = sourceIndex
        .flatMap { ScreenSelection.adjacentScreenIndex(to: $0, in: screenFrames, direction: next ? .next : .previous) }
        .map { screens[$0] }
    }
    return LensScreenDetectionResult(sourceScreen: sourceScreen, destinationScreen: destinationScreen)
  }
}
