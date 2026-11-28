import CoreGraphics
import Foundation

/// A calculated window frame and the action that produced it.
@objc(SpectacleWindowPositionCalculationResult)
final class SpectacleWindowPositionCalculationResult: NSObject {
  /// A `kSpectacleWindowAction…` constant.
  @objc let action: String
  @objc let windowRect: CGRect

  @objc init(action: String, windowRect: CGRect) {
    self.action = action
    self.windowRect = windowRect
    super.init()
  }

  @objc(resultWithAction:windowRect:)
  static func result(action: String, windowRect: CGRect) -> SpectacleWindowPositionCalculationResult {
    SpectacleWindowPositionCalculationResult(action: action, windowRect: windowRect)
  }
}
