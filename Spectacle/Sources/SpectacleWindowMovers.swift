import CoreGraphics
import Foundation

/// Moves a window to a frame. Movers wrap each other: each does its part and then hands the move
/// to its inner mover. The app uses Standard → Quantized → BestEffort.
///
/// `windowRect` is in accessibility (top-left origin) coordinates. `frameOfScreen` is
/// `CGRect.null` when replaying undo/redo history.
protocol SpectacleWindowMover: AnyObject {
  func moveWindowRect(
    _ windowRect: CGRect,
    frameOfScreen: CGRect,
    visibleFrameOfScreen: CGRect,
    frontmostWindowElement: SpectacleAccessibilityElement,
    action: String)
}

/// Sets the window's frame.
final class SpectacleStandardWindowMover: SpectacleWindowMover {
  private let innerWindowMover: SpectacleWindowMover?

  init(innerWindowMover: SpectacleWindowMover? = nil) {
    self.innerWindowMover = innerWindowMover
  }

  func moveWindowRect(
    _ windowRect: CGRect,
    frameOfScreen: CGRect,
    visibleFrameOfScreen: CGRect,
    frontmostWindowElement: SpectacleAccessibilityElement,
    action: String
  ) {
    guard !frontmostWindowElement.rectOfElement().isNull else {
      return
    }
    frontmostWindowElement.setRectOfElement(windowRect)
    innerWindowMover?.moveWindowRect(
      windowRect, frameOfScreen: frameOfScreen, visibleFrameOfScreen: visibleFrameOfScreen,
      frontmostWindowElement: frontmostWindowElement, action: action)
  }
}

/// Handles windows that only resize in steps (such as Terminal, which sizes to whole character
/// cells) and so end up larger than asked: shrinks the requested size until the window fits, giving
/// up below 85%, then centers the window in the requested frame.
final class SpectacleQuantizedWindowMover: SpectacleWindowMover {
  private let innerWindowMover: SpectacleWindowMover?

  init(innerWindowMover: SpectacleWindowMover? = nil) {
    self.innerWindowMover = innerWindowMover
  }

  func moveWindowRect(
    _ windowRect: CGRect,
    frameOfScreen: CGRect,
    visibleFrameOfScreen: CGRect,
    frontmostWindowElement: SpectacleAccessibilityElement,
    action: String
  ) {
    var movedWindowRect = frontmostWindowElement.rectOfElement()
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
      }
      adjustedWindowRect.origin.x += floor((windowRect.size.width - movedWindowRect.size.width) / 2)
      adjustedWindowRect.origin.y += floor((windowRect.size.height - movedWindowRect.size.height) / 2)
      frontmostWindowElement.setRectOfElement(adjustedWindowRect)
    }
    innerWindowMover?.moveWindowRect(
      windowRect, frameOfScreen: frameOfScreen, visibleFrameOfScreen: visibleFrameOfScreen,
      frontmostWindowElement: frontmostWindowElement, action: action)
  }
}

/// After the inner mover runs, pulls a window that ended up partly off the visible frame (because it
/// refused the requested size) back onto it.
final class SpectacleBestEffortWindowMover: SpectacleWindowMover {
  private let innerWindowMover: SpectacleWindowMover?

  init(innerWindowMover: SpectacleWindowMover? = nil) {
    self.innerWindowMover = innerWindowMover
  }

  func moveWindowRect(
    _ windowRect: CGRect,
    frameOfScreen: CGRect,
    visibleFrameOfScreen: CGRect,
    frontmostWindowElement: SpectacleAccessibilityElement,
    action: String
  ) {
    innerWindowMover?.moveWindowRect(
      windowRect, frameOfScreen: frameOfScreen, visibleFrameOfScreen: visibleFrameOfScreen,
      frontmostWindowElement: frontmostWindowElement, action: action)
    var movedWindowRect = frontmostWindowElement.rectOfElement()
    let previouslyMovedWindowRect = movedWindowRect
    if movedWindowRect.origin.x < visibleFrameOfScreen.origin.x {
      movedWindowRect.origin.x = visibleFrameOfScreen.origin.x
    } else if movedWindowRect.origin.x + movedWindowRect.size.width
      > visibleFrameOfScreen.origin.x + visibleFrameOfScreen.size.width
    {
      movedWindowRect.origin.x =
        visibleFrameOfScreen.origin.x + visibleFrameOfScreen.size.width - movedWindowRect.size.width
    }
    movedWindowRect = SpectacleAccessibilityElement.normalizeCoordinates(
      of: movedWindowRect, frameOfScreen: frameOfScreen)
    if movedWindowRect.origin.y < visibleFrameOfScreen.origin.y {
      movedWindowRect.origin.y = visibleFrameOfScreen.origin.y
    } else if movedWindowRect.origin.y + movedWindowRect.size.height
      > visibleFrameOfScreen.origin.y + visibleFrameOfScreen.size.height
    {
      movedWindowRect.origin.y =
        visibleFrameOfScreen.origin.y + visibleFrameOfScreen.size.height - movedWindowRect.size.height
    }
    movedWindowRect = SpectacleAccessibilityElement.normalizeCoordinates(
      of: movedWindowRect, frameOfScreen: frameOfScreen)
    if movedWindowRect != previouslyMovedWindowRect {
      frontmostWindowElement.setRectOfElement(movedWindowRect)
    }
  }
}
