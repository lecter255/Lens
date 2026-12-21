/// A window action that moves or resizes the frontmost window.
///
/// The raw values match the Objective-C `kLensWindowAction…` constants, so the two sides can
/// pass actions to each other as strings while the app is being ported to Swift. Undo and redo
/// aren't layout actions (they replay history), so they aren't listed here.
public enum WindowAction: String, CaseIterable {
  case center = "LensWindowActionCenter"
  case fullscreen = "LensWindowActionFullscreen"
  case leftHalf = "LensWindowActionLeftHalf"
  case rightHalf = "LensWindowActionRightHalf"
  case topHalf = "LensWindowActionTopHalf"
  case bottomHalf = "LensWindowActionBottomHalf"
  // The top or bottom half of the screen, centered left to right, at an adjustable width.
  case centerTop = "LensWindowActionCenterTop"
  case centerBottom = "LensWindowActionCenterBottom"
  case upperLeft = "LensWindowActionUpperLeft"
  case upperRight = "LensWindowActionUpperRight"
  case lowerLeft = "LensWindowActionLowerLeft"
  case lowerRight = "LensWindowActionLowerRight"
  case nextDisplay = "LensWindowActionNextDisplay"
  case previousDisplay = "LensWindowActionPreviousDisplay"
  case nextThird = "LensWindowActionNextThird"
  case previousThird = "LensWindowActionPreviousThird"
  case larger = "LensWindowActionLarger"
  case smaller = "LensWindowActionSmaller"
  // Fixed sizes beyond halves, corners and thirds.
  case leftSixty = "LensWindowActionLeftSixty"
  case rightForty = "LensWindowActionRightForty"
  case centerSeventy = "LensWindowActionCenterSeventy"
  case readingColumn = "LensWindowActionReadingColumn"
  // Sizes people set themselves in Settings (see `CustomLayouts`).
  case custom1 = "LensWindowActionCustom1"
  case custom2 = "LensWindowActionCustom2"
  case custom3 = "LensWindowActionCustom3"
}
