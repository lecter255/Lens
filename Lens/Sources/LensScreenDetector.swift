import AppKit

/// Finds the screen a window is on and, for the next and previous display actions, the screen it
/// should move to. The selection logic lives in LensCore (`ScreenSelection`), where it is
/// tested on its own; this class maps `NSScreen` objects to and from the frames it works with.
///
/// Not final so the tests can replace it with a fake.
class LensScreenDetector {
  struct Result {
    /// The screen the window is on.
    let source: NSScreen
    /// The screen it should end up on. The same as `source` except for the display actions.
    let destination: NSScreen
  }

  /// The screens for `action`, or for just locating the window when `action` is nil. Nil if there is
  /// nowhere to go, such as the next display with only one attached.
  ///
  /// `windowRect` is the window's frame in accessibility coordinates.
  func screens(
    for action: WindowAction?, windowRect: CGRect, among screens: [NSScreen], mainScreen: NSScreen?
  ) -> Result? {
    let screenFrames = screens.map { Rect($0.frame) }
    let sourceIndex = ScreenSelection.screenIndex(
      containing: Rect(windowRect),
      screens: screenFrames,
      primaryScreenHeight: Double(LensScreenGeometry.primaryScreenHeight(of: screens)),
      fallback: mainScreen.flatMap { screens.firstIndex(of: $0) })
    guard let source = sourceIndex.map({ screens[$0] }) ?? mainScreen else {
      return nil
    }
    let direction: ScreenSelection.Direction
    switch action {
    case .nextDisplay: direction = .next
    case .previousDisplay: direction = .previous
    default: return Result(source: source, destination: source)
    }
    guard let index = sourceIndex,
      let destinationIndex = ScreenSelection.adjacentScreenIndex(to: index, in: screenFrames, direction: direction)
    else {
      return nil
    }
    return Result(source: source, destination: screens[destinationIndex])
  }
}
