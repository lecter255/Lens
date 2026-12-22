import CoreGraphics
import Foundation

/// Moves a window to a frame. Movers wrap each other: each does its part and then hands the move
/// to its inner mover. The app uses Standard → Quantized → BestEffort.
///
/// `windowRect` is in accessibility (top-left origin) coordinates, `visibleFrameOfScreen` in AppKit's.
///
/// An app that is busy may not answer when asked for its window's frame, which then reads as
/// `CGRect.null`. The movers that correct a window's frame leave it alone then: they can't tell where
/// it is, and correcting from a null frame would throw it off the screen.
protocol LensWindowMover: AnyObject {
  func moveWindowRect(
    _ windowRect: CGRect,
    visibleFrameOfScreen: CGRect,
    frontmostWindowElement: LensAccessibilityElement,
    action: String)
}

/// Sets the window's frame.
final class LensStandardWindowMover: LensWindowMover {
  private let innerWindowMover: LensWindowMover?

  init(innerWindowMover: LensWindowMover? = nil) {
    self.innerWindowMover = innerWindowMover
  }

  func moveWindowRect(
    _ windowRect: CGRect,
    visibleFrameOfScreen: CGRect,
    frontmostWindowElement: LensAccessibilityElement,
    action: String
  ) {
    guard !frontmostWindowElement.rectOfElement().isNull else {
      return
    }
    frontmostWindowElement.setRectOfElement(windowRect)
    innerWindowMover?.moveWindowRect(
      windowRect, visibleFrameOfScreen: visibleFrameOfScreen,
      frontmostWindowElement: frontmostWindowElement, action: action)
  }
}

/// Handles windows that only resize in steps (such as Terminal, which sizes to whole character
/// cells) and so end up larger than asked: shrinks the requested size until the window fits, giving
/// up below 85%, then centers the window in the requested frame.
final class LensQuantizedWindowMover: LensWindowMover {
  private let innerWindowMover: LensWindowMover?

  init(innerWindowMover: LensWindowMover? = nil) {
    self.innerWindowMover = innerWindowMover
  }

  func moveWindowRect(
    _ windowRect: CGRect,
    visibleFrameOfScreen: CGRect,
    frontmostWindowElement: LensAccessibilityElement,
    action: String
  ) {
    var movedWindowRect = frontmostWindowElement.rectOfElement()
    guard !movedWindowRect.isNull else {
      return
    }
    if movedWindowRect != windowRect {
      var adjustedWindowRect = windowRect
      while movedWindowRect.size.width > windowRect.size.width || movedWindowRect.size.height > windowRect.size.height {
        if movedWindowRect.size.width > windowRect.size.width {
          adjustedWindowRect.size.width -= 2
        }
        if movedWindowRect.size.height > windowRect.size.height {
          adjustedWindowRect.size.height -= 2
        }
        if adjustedWindowRect.size.width < windowRect.size.width * 0.85
          || adjustedWindowRect.size.height < windowRect.size.height * 0.85
        {
          break
        }
        frontmostWindowElement.setRectOfElement(adjustedWindowRect)
        movedWindowRect = frontmostWindowElement.rectOfElement()
        guard !movedWindowRect.isNull else {
          return
        }
      }
      adjustedWindowRect.origin.x += floor((windowRect.size.width - movedWindowRect.size.width) / 2)
      adjustedWindowRect.origin.y += floor((windowRect.size.height - movedWindowRect.size.height) / 2)
      frontmostWindowElement.setRectOfElement(adjustedWindowRect)
    }
    innerWindowMover?.moveWindowRect(
      windowRect, visibleFrameOfScreen: visibleFrameOfScreen,
      frontmostWindowElement: frontmostWindowElement, action: action)
  }
}

/// After the inner mover runs, pulls a window that ended up partly off the visible frame (because it
/// refused the requested size) back onto it.
final class LensBestEffortWindowMover: LensWindowMover {
  private let innerWindowMover: LensWindowMover?
  private let primaryScreenHeight: () -> CGFloat

  /// `primaryScreenHeight` is for tests; the app uses the current primary screen's.
  init(
    innerWindowMover: LensWindowMover? = nil,
    primaryScreenHeight: @escaping () -> CGFloat = { LensScreenGeometry.primaryScreenHeight() }
  ) {
    self.innerWindowMover = innerWindowMover
    self.primaryScreenHeight = primaryScreenHeight
  }

  func moveWindowRect(
    _ windowRect: CGRect,
    visibleFrameOfScreen: CGRect,
    frontmostWindowElement: LensAccessibilityElement,
    action: String
  ) {
    innerWindowMover?.moveWindowRect(
      windowRect, visibleFrameOfScreen: visibleFrameOfScreen,
      frontmostWindowElement: frontmostWindowElement, action: action)
    let movedWindowRect = frontmostWindowElement.rectOfElement()
    guard !movedWindowRect.isNull else {
      return
    }
    let height = primaryScreenHeight()
    var frame = LensScreenGeometry.flipped(movedWindowRect, primaryScreenHeight: height)
    if frame.minX < visibleFrameOfScreen.minX {
      frame.origin.x = visibleFrameOfScreen.minX
    } else if frame.maxX > visibleFrameOfScreen.maxX {
      frame.origin.x = visibleFrameOfScreen.maxX - frame.width
    }
    if frame.minY < visibleFrameOfScreen.minY {
      frame.origin.y = visibleFrameOfScreen.minY
    } else if frame.maxY > visibleFrameOfScreen.maxY {
      frame.origin.y = visibleFrameOfScreen.maxY - frame.height
    }
    let correctedWindowRect = LensScreenGeometry.flipped(frame, primaryScreenHeight: height)
    if correctedWindowRect != movedWindowRect {
      frontmostWindowElement.setRectOfElement(correctedWindowRect)
    }
  }
}
