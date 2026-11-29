import CoreGraphics
import Foundation

/// Calculates a window's new frame for an action, using SpectacleCore's `WindowLayout`.
/// SpectacleCore stays free of CoreGraphics and Objective-C so it can be built and tested on any
/// platform; this class does the conversions.
///
/// Not final so the tests can replace it with a fake.
@objc(SpectacleWindowPositionCalculator)
class SpectacleWindowPositionCalculator: NSObject {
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

  /// The frame for the window after `action` (a `WindowAction` raw value), or nil if the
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
      fraction: Fraction(numerator: fractionNumerator, denominator: fractionDenominator),
      gap: LayoutSettings.gap,
      customRegions: LayoutSettings.customRegions)
    return SpectacleWindowPositionCalculationResult(action: action, windowRect: CGRect(frame))
  }
}

/// The layout settings people change in Settings: the gap between windows and the custom sizes.
enum LayoutSettings {
  static let changedNotification = Notification.Name("LensLayoutSettingsChangedNotification")

  /// The gap between snapped windows, in points (0 when unset).
  static var gap: Double {
    get { WindowGap.clamped(UserDefaults.standard.double(forKey: WindowGap.defaultsKey)) }
    set {
      UserDefaults.standard.set(WindowGap.clamped(newValue), forKey: WindowGap.defaultsKey)
      NotificationCenter.default.post(name: changedNotification, object: nil)
    }
  }

  /// The regions of Custom 1, 2 and 3, as shares of the screen with a top-left origin.
  static var customRegions: [Rect] {
    get { CustomLayouts.regions(fromStored: UserDefaults.standard.stringArray(forKey: CustomLayouts.defaultsKey)) }
    set {
      UserDefaults.standard.set(
        CustomLayouts.storedValue(of: newValue.map(CustomLayouts.clamped)), forKey: CustomLayouts.defaultsKey)
      NotificationCenter.default.post(name: changedNotification, object: nil)
    }
  }
}
