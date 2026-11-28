import AppKit

/// The screen a window is on and the screen it should move to. Either can be nil when detection
/// fails, such as moving to the next display with only one screen attached.
@objc(SpectacleScreenDetectionResult)
final class SpectacleScreenDetectionResult: NSObject {
  @objc let sourceScreen: NSScreen?
  @objc let destinationScreen: NSScreen?

  @objc init(sourceScreen: NSScreen?, destinationScreen: NSScreen?) {
    self.sourceScreen = sourceScreen
    self.destinationScreen = destinationScreen
    super.init()
  }

  @objc(resultWithSourceScreen:destinationScreen:)
  static func result(sourceScreen: NSScreen?, destinationScreen: NSScreen?) -> SpectacleScreenDetectionResult {
    SpectacleScreenDetectionResult(sourceScreen: sourceScreen, destinationScreen: destinationScreen)
  }
}
