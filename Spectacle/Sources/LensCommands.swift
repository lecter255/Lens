import Foundation

/// Shortcuts that do something other than lay out the front window. Their raw values travel the
/// same way window actions do (as `SpectacleShortcut.windowAction`), so the app delegate can tell
/// them apart by prefix.
enum LensCommand: String, CaseIterable {
  case showLayoutPanel = "LensCommandShowLayoutPanel"
  case restoreWorkspace1 = "LensCommandRestoreWorkspace1"
  case restoreWorkspace2 = "LensCommandRestoreWorkspace2"
  case restoreWorkspace3 = "LensCommandRestoreWorkspace3"
  case saveWorkspace1 = "LensCommandSaveWorkspace1"
  case saveWorkspace2 = "LensCommandSaveWorkspace2"
  case saveWorkspace3 = "LensCommandSaveWorkspace3"
  case showGridOverlay = "LensCommandShowGridOverlay"
  case focusLeft = "LensCommandFocusLeft"
  case focusRight = "LensCommandFocusRight"
  case focusUp = "LensCommandFocusUp"
  case focusDown = "LensCommandFocusDown"

  /// For the focus commands, the direction they move focus.
  var focusDirection: FocusDirection? {
    switch self {
    case .focusLeft: return .left
    case .focusRight: return .right
    case .focusUp: return .up
    case .focusDown: return .down
    default: return nil
    }
  }

  /// For the workspace commands, the slot they act on (from 0).
  var workspaceSlot: Int? {
    switch self {
    case .restoreWorkspace1, .saveWorkspace1: return 0
    case .restoreWorkspace2, .saveWorkspace2: return 1
    case .restoreWorkspace3, .saveWorkspace3: return 2
    default: return nil
    }
  }

  var isSaveWorkspace: Bool {
    self == .saveWorkspace1 || self == .saveWorkspace2 || self == .saveWorkspace3
  }

  static let prefix = "LensCommand"
}

/// Routes a shortcut's action to whoever handles it. The app delegate installs the handler at
/// launch; shortcuts set from the settings window use it too, so they run commands as well as
/// window moves.
enum LensActionRouter {
  static var handler: ((String) -> Void)?
}
