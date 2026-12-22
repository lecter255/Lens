/// Something a shortcut can do besides laying out the front window.
public enum AppCommand: Hashable {
  case showLayoutPanel
  case showGridOverlay
  /// Workspace slots count from 0.
  case restoreWorkspace(Int)
  case saveWorkspace(Int)
  case focus(FocusDirection)
}

/// What a shortcut, a tile or a button does.
public enum ShortcutTarget: Hashable {
  case layout(WindowAction)
  case undo
  case redo
  case command(AppCommand)
}

/// Every shortcut the app offers, grouped the way the settings window shows them. This is the one
/// list of shortcuts: what each does, its name in Settings and its default keys all come from here,
/// so a new shortcut is one new entry.
///
/// Shortcut names are the keys the app stores shortcuts under ("MoveToLeftHalf" and so on), so they
/// must never change.
public enum ShortcutCatalog {
  public struct Entry: Equatable, Hashable {
    /// The name the shortcut is stored under.
    public var shortcutName: String
    public var target: ShortcutTarget
    /// The name shown in the settings window.
    public var title: String
    /// The keys it starts with, such as "alt+cmd+left", or nil if it starts out unset.
    public var defaultKeyBinding: String?

    /// The layout it performs, or nil for undo, redo and the commands.
    public var action: WindowAction? {
      if case .layout(let action) = target {
        return action
      }
      return nil
    }
  }

  public struct Section: Equatable {
    public var title: String
    public var entries: [Entry]
  }

  public static let sections: [Section] = [
    Section(title: "Halves", entries: [
      layout("MoveToLeftHalf", .leftHalf, "alt+cmd+left"),
      layout("MoveToRightHalf", .rightHalf, "alt+cmd+right"),
      layout("MoveToTopHalf", .topHalf, "alt+cmd+up"),
      layout("MoveToBottomHalf", .bottomHalf, "alt+cmd+down"),
      layout("MoveToCenterTop", .centerTop, "ctrl+cmd+up"),
      layout("MoveToCenterBottom", .centerBottom, "ctrl+cmd+down"),
    ]),
    Section(title: "Corners", entries: [
      layout("MoveToUpperLeft", .upperLeft, "ctrl+cmd+left"),
      layout("MoveToUpperRight", .upperRight, "ctrl+cmd+right"),
      layout("MoveToLowerLeft", .lowerLeft, "ctrl+shift+cmd+left"),
      layout("MoveToLowerRight", .lowerRight, "ctrl+shift+cmd+right"),
    ]),
    Section(title: "Center, fill and size", entries: [
      layout("MoveToCenter", .center, "alt+cmd+c"),
      layout("MoveToFullscreen", .fullscreen, "alt+cmd+f"),
      layout("MakeLarger", .larger, "ctrl+alt+shift+right"),
      layout("MakeSmaller", .smaller, "ctrl+alt+shift+left"),
    ]),
    Section(title: "Thirds", entries: [
      layout("MoveToNextThird", .nextThird, "ctrl+alt+right"),
      layout("MoveToPreviousThird", .previousThird, "ctrl+alt+left"),
    ]),
    Section(title: "More sizes", entries: [
      layout("MoveToLeftSixty", .leftSixty, "ctrl+alt+cmd+6"),
      layout("MoveToRightForty", .rightForty, "ctrl+alt+cmd+4"),
      layout("MoveToCenterSeventy", .centerSeventy, "ctrl+alt+cmd+c"),
      layout("MoveToReadingColumn", .readingColumn, "ctrl+alt+cmd+r"),
    ]),
    Section(title: "Custom sizes", entries: [
      layout("MoveToCustom1", .custom1, nil),
      layout("MoveToCustom2", .custom2, nil),
      layout("MoveToCustom3", .custom3, nil),
    ]),
    Section(title: "Displays", entries: [
      layout("MoveToNextDisplay", .nextDisplay, "ctrl+alt+cmd+right"),
      layout("MoveToPreviousDisplay", .previousDisplay, "ctrl+alt+cmd+left"),
    ]),
    Section(title: "History", entries: [
      Entry(shortcutName: "UndoLastMove", target: .undo, title: "Undo Last Move", defaultKeyBinding: "alt+cmd+z"),
      Entry(
        shortcutName: "RedoLastMove", target: .redo, title: "Redo Last Move", defaultKeyBinding: "alt+shift+cmd+z"),
    ]),
    Section(title: "Workspaces", entries: [
      command("RestoreWorkspace1", .restoreWorkspace(0), "Restore Workspace 1", "ctrl+alt+cmd+1"),
      command("RestoreWorkspace2", .restoreWorkspace(1), "Restore Workspace 2", "ctrl+alt+cmd+2"),
      command("RestoreWorkspace3", .restoreWorkspace(2), "Restore Workspace 3", "ctrl+alt+cmd+3"),
      command("SaveWorkspace1", .saveWorkspace(0), "Save Workspace 1", "ctrl+alt+shift+cmd+1"),
      command("SaveWorkspace2", .saveWorkspace(1), "Save Workspace 2", "ctrl+alt+shift+cmd+2"),
      command("SaveWorkspace3", .saveWorkspace(2), "Save Workspace 3", "ctrl+alt+shift+cmd+3"),
    ]),
    Section(title: "Focus", entries: [
      command("FocusLeft", .focus(.left), "Focus Window to the Left", "ctrl+shift+left"),
      command("FocusRight", .focus(.right), "Focus Window to the Right", "ctrl+shift+right"),
      command("FocusUp", .focus(.up), "Focus Window Above", "ctrl+shift+up"),
      command("FocusDown", .focus(.down), "Focus Window Below", "ctrl+shift+down"),
    ]),
    Section(title: "Tools", entries: [
      command("ShowLayoutPanel", .showLayoutPanel, "Show Layout Panel", "ctrl+alt+cmd+space"),
      command("ShowGridOverlay", .showGridOverlay, "Show Grid and Shortcuts", "ctrl+alt+cmd+g"),
    ]),
  ]

  public static let entries: [Entry] = sections.flatMap(\.entries)

  private static let entriesByName: [String: Entry] = Dictionary(
    entries.map { ($0.shortcutName, $0) }, uniquingKeysWith: { first, _ in first })

  public static func entry(named shortcutName: String) -> Entry? {
    entriesByName[shortcutName]
  }

  private static func layout(_ shortcutName: String, _ action: WindowAction, _ defaultKeyBinding: String?) -> Entry {
    Entry(
      shortcutName: shortcutName, target: .layout(action), title: action.title, defaultKeyBinding: defaultKeyBinding)
  }

  private static func command(
    _ shortcutName: String, _ command: AppCommand, _ title: String, _ defaultKeyBinding: String?
  ) -> Entry {
    Entry(shortcutName: shortcutName, target: .command(command), title: title, defaultKeyBinding: defaultKeyBinding)
  }
}
