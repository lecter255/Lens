/// Every shortcut the app offers, grouped the way the settings window shows them.
///
/// Shortcut names match the keys the app stores shortcuts under ("MoveToLeftHalf" and so on).
public enum ShortcutCatalog {
  public struct Entry: Equatable, Hashable {
    /// The name the shortcut is stored under.
    public var shortcutName: String
    /// The layout it performs, or nil for undo and redo.
    public var action: WindowAction?
    /// The name shown in the settings window.
    public var title: String
  }

  public struct Section: Equatable {
    public var title: String
    public var entries: [Entry]
  }

  public static let sections: [Section] = [
    Section(title: "Halves", entries: [
      entry("MoveToLeftHalf", .leftHalf),
      entry("MoveToRightHalf", .rightHalf),
      entry("MoveToTopHalf", .topHalf),
      entry("MoveToBottomHalf", .bottomHalf),
      entry("MoveToCenterTop", .centerTop),
      entry("MoveToCenterBottom", .centerBottom),
    ]),
    Section(title: "Corners", entries: [
      entry("MoveToUpperLeft", .upperLeft),
      entry("MoveToUpperRight", .upperRight),
      entry("MoveToLowerLeft", .lowerLeft),
      entry("MoveToLowerRight", .lowerRight),
    ]),
    Section(title: "Center, fill and size", entries: [
      entry("MoveToCenter", .center),
      entry("MoveToFullscreen", .fullscreen),
      entry("MakeLarger", .larger),
      entry("MakeSmaller", .smaller),
    ]),
    Section(title: "Thirds", entries: [
      entry("MoveToNextThird", .nextThird),
      entry("MoveToPreviousThird", .previousThird),
    ]),
    Section(title: "More sizes", entries: [
      entry("MoveToLeftSixty", .leftSixty),
      entry("MoveToRightForty", .rightForty),
      entry("MoveToCenterSeventy", .centerSeventy),
      entry("MoveToReadingColumn", .readingColumn),
    ]),
    Section(title: "Custom sizes", entries: [
      entry("MoveToCustom1", .custom1),
      entry("MoveToCustom2", .custom2),
      entry("MoveToCustom3", .custom3),
    ]),
    Section(title: "Displays", entries: [
      entry("MoveToNextDisplay", .nextDisplay),
      entry("MoveToPreviousDisplay", .previousDisplay),
    ]),
    Section(title: "History", entries: [
      Entry(shortcutName: "UndoLastMove", action: nil, title: "Undo Last Move"),
      Entry(shortcutName: "RedoLastMove", action: nil, title: "Redo Last Move"),
    ]),
    Section(title: "Workspaces", entries: [
      Entry(shortcutName: "RestoreWorkspace1", action: nil, title: "Restore Workspace 1"),
      Entry(shortcutName: "RestoreWorkspace2", action: nil, title: "Restore Workspace 2"),
      Entry(shortcutName: "RestoreWorkspace3", action: nil, title: "Restore Workspace 3"),
      Entry(shortcutName: "SaveWorkspace1", action: nil, title: "Save Workspace 1"),
      Entry(shortcutName: "SaveWorkspace2", action: nil, title: "Save Workspace 2"),
      Entry(shortcutName: "SaveWorkspace3", action: nil, title: "Save Workspace 3"),
    ]),
    Section(title: "Focus", entries: [
      Entry(shortcutName: "FocusLeft", action: nil, title: "Focus Window to the Left"),
      Entry(shortcutName: "FocusRight", action: nil, title: "Focus Window to the Right"),
      Entry(shortcutName: "FocusUp", action: nil, title: "Focus Window Above"),
      Entry(shortcutName: "FocusDown", action: nil, title: "Focus Window Below"),
    ]),
    Section(title: "Tools", entries: [
      Entry(shortcutName: "ShowLayoutPanel", action: nil, title: "Show Layout Panel"),
      Entry(shortcutName: "ShowGridOverlay", action: nil, title: "Show Grid and Shortcuts"),
    ]),
  ]

  /// Shortcuts that don't lay out the window: undo, redo and the tools.
  public static var commandEntries: [Entry] {
    entries.filter { $0.action == nil }
  }

  public static var entries: [Entry] {
    sections.flatMap(\.entries)
  }

  public static func entry(named shortcutName: String) -> Entry? {
    entries.first { $0.shortcutName == shortcutName }
  }

  private static func entry(_ shortcutName: String, _ action: WindowAction) -> Entry {
    Entry(shortcutName: shortcutName, action: action, title: action.title)
  }
}
