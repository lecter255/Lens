import CoreGraphics
import Foundation

/// Calculates a window's new frame for an action, using LensCore's `WindowLayout` and the layout
/// settings people chose. LensCore stays free of CoreGraphics so it can be built and tested on any
/// platform; this class does the conversions.
///
/// Not final so the tests can replace it with a fake.
class LensWindowPositionCalculator {
  /// The frame for the window after `action`. Halves, corners and center bands take `fraction` of the
  /// screen along the action's axis; other actions ignore it.
  func calculateWindowRect(
    _ windowRect: CGRect,
    visibleFrameOfSourceScreen: CGRect,
    visibleFrameOfDestinationScreen: CGRect,
    action: WindowAction,
    fraction: Fraction
  ) -> CGRect {
    CGRect(WindowLayout.frame(
      for: action,
      window: Rect(windowRect),
      sourceScreen: Rect(visibleFrameOfSourceScreen),
      destinationScreen: Rect(visibleFrameOfDestinationScreen),
      fraction: fraction,
      gap: LayoutSettings.gap,
      customRegions: LayoutSettings.customRegions))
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
