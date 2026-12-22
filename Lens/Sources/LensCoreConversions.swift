import AppKit

// Conversions between AppKit/CoreGraphics rects and LensCore's `Rect`. LensCore stays
// free of CoreGraphics so it can be built and tested on any platform.

extension Rect {
  init(_ rect: CGRect) {
    self.init(
      x: Double(rect.origin.x),
      y: Double(rect.origin.y),
      width: Double(rect.size.width),
      height: Double(rect.size.height))
  }
}

extension CGRect {
  init(_ rect: Rect) {
    self.init(x: rect.x, y: rect.y, width: rect.width, height: rect.height)
  }
}

/// Converts frames between the two coordinate spaces macOS uses. AppKit (`NSScreen`, `NSWindow`)
/// puts the origin at the bottom left of the primary screen with y growing upwards; the
/// Accessibility API and the window server put it at the primary screen's top left with y growing
/// downwards. The primary screen is the one with the menu bar, always first in `NSScreen.screens`.
enum LensScreenGeometry {
  static func primaryScreenHeight(of screens: [NSScreen] = NSScreen.screens) -> CGFloat {
    screens.first?.frame.height ?? 0
  }

  /// `rect` in the other coordinate space. The conversion is its own inverse, and doesn't depend on
  /// which screen the rect is on.
  static func flipped(_ rect: CGRect, primaryScreenHeight: CGFloat = LensScreenGeometry.primaryScreenHeight()) -> CGRect {
    CGRect(ScreenSelection.flipped(Rect(rect), primaryScreenHeight: Double(primaryScreenHeight)))
  }
}
