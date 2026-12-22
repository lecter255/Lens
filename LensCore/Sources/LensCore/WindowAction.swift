/// A window action that moves or resizes the frontmost window.
///
/// Undo and redo aren't layout actions (they replay history), so they aren't listed here; see
/// `ShortcutTarget`.
public enum WindowAction: CaseIterable {
  case center
  case fullscreen
  case leftHalf
  case rightHalf
  case topHalf
  case bottomHalf
  // The top or bottom half of the screen, centered left to right, at an adjustable width.
  case centerTop
  case centerBottom
  case upperLeft
  case upperRight
  case lowerLeft
  case lowerRight
  case nextDisplay
  case previousDisplay
  case nextThird
  case previousThird
  case larger
  case smaller
  // Fixed sizes beyond halves, corners and thirds.
  case leftSixty
  case rightForty
  case centerSeventy
  case readingColumn
  // Sizes people set themselves in Settings (see `CustomLayouts`).
  case custom1
  case custom2
  case custom3
}
