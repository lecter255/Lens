import CoreGraphics
import Foundation

/// Calculates a window's new frame for an action, using SpectacleCore's `WindowLayout`.
/// SpectacleCore stays free of CoreGraphics and Objective-C so it can be built and tested on any
/// platform; this class does the conversions.
///
/// Not final so the specs can replace it with a fake.
@objc(SpectacleWindowPositionCalculator)
class SpectacleWindowPositionCalculator: NSObject {
  /// Kept for the Objective-C calculation specs, which still pass an error handler. The layout
  /// calculations used to be JavaScript, which could throw; SpectacleCore can't fail, so the handler
  /// is never called.
  @objc(initWithErrorHandler:)
  convenience init(errorHandler: ((String) -> Void)?) {
    self.init()
  }

  @objc(calculateWindowRect:visibleFrameOfSourceScreen:visibleFrameOfDestinationScreen:action:)
  func calculateWindowRect(
    _ windowRect: CGRect,
    visibleFrameOfSourceScreen: CGRect,
    visibleFrameOfDestinationScreen: CGRect,
    action: String
  ) -> SpectacleWindowPositionCalculationResult? {
    calculateWindowRect(
      windowRect,
      visibleFrameOfSourceScreen: visibleFrameOfSourceScreen,
      visibleFrameOfDestinationScreen: visibleFrameOfDestinationScreen,
      action: action,
      fractionNumerator: 1,
      fractionDenominator: 2)
  }

  /// The frame for the window after `action` (a `kSpectacleWindowAction…` constant), or nil if the
  /// action isn't a layout action (undo, redo, none).
  ///
  /// For halves and corners the window takes `fractionNumerator / fractionDenominator` of the
  /// screen along the action's axis. Other actions ignore the fraction.
  @objc(calculateWindowRect:visibleFrameOfSourceScreen:visibleFrameOfDestinationScreen:action:fractionNumerator:fractionDenominator:)
  func calculateWindowRect(
    _ windowRect: CGRect,
    visibleFrameOfSourceScreen: CGRect,
    visibleFrameOfDestinationScreen: CGRect,
    action: String,
    fractionNumerator: Double,
    fractionDenominator: Double
  ) -> SpectacleWindowPositionCalculationResult? {
    guard let windowAction = WindowAction(rawValue: action), fractionDenominator != 0 else {
      return nil
    }
    let frame = WindowLayout.frame(
      for: windowAction,
      window: Rect(windowRect),
      sourceScreen: Rect(visibleFrameOfSourceScreen),
      destinationScreen: Rect(visibleFrameOfDestinationScreen),
      fraction: Fraction(numerator: fractionNumerator, denominator: fractionDenominator))
    return SpectacleWindowPositionCalculationResult(action: action, windowRect: CGRect(frame))
  }
}
