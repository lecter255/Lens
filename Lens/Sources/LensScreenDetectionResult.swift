import AppKit

/// The screen a window is on and the screen it should move to. Either can be nil when detection
/// fails, such as moving to the next display with only one screen attached.
@objc(LensScreenDetectionResult)
final class LensScreenDetectionResult: NSObject {
  @objc let sourceScreen: NSScreen?
  @objc let destinationScreen: NSScreen?

  @objc init(sourceScreen: NSScreen?, destinationScreen: NSScreen?) {
    self.sourceScreen = sourceScreen
    self.destinationScreen = destinationScreen
    super.init()
  }

  @objc(resultWithSourceScreen:destinationScreen:)
  static func result(sourceScreen: NSScreen?, destinationScreen: NSScreen?) -> LensScreenDetectionResult {
    LensScreenDetectionResult(sourceScreen: sourceScreen, destinationScreen: destinationScreen)
  }
}
