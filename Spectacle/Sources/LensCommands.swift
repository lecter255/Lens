import Foundation

/// Shortcuts that do something other than lay out the front window. Their raw values travel the
/// same way window actions do (as `SpectacleShortcut.windowAction`), so the app delegate can tell
/// them apart by prefix.
enum LensCommand: String, CaseIterable {
  case showLayoutPanel = "LensCommandShowLayoutPanel"

  static let prefix = "LensCommand"
}

/// Routes a shortcut's action to whoever handles it. The app delegate installs the handler at
/// launch; shortcuts set from the settings window use it too, so they run commands as well as
/// window moves.
enum LensActionRouter {
  static var handler: ((String) -> Void)?
}
