import XCTest

@testable import LensCore

final class ShortcutCatalogTests: XCTestCase {
  func testListsEveryLayoutOnce() {
    let entries = ShortcutCatalog.entries
    XCTAssertEqual(Set(entries.map(\.shortcutName)).count, entries.count)
    XCTAssertEqual(Set(entries.map(\.target)).count, entries.count)
    XCTAssertEqual(Set(entries.compactMap(\.action)), Set(WindowAction.allCases))
  }

  /// People's shortcuts are stored under these names, so a name must never change. Changing the keys
  /// of one needs an entry in the app's `LensDefaultShortcuts.retiredKeyBindings`. "" means unset.
  func testStoredNamesAndDefaultKeysStayTheSame() {
    let shipped: [String: String] = [
      "MoveToLeftHalf": "alt+cmd+left",
      "MoveToRightHalf": "alt+cmd+right",
      "MoveToTopHalf": "alt+cmd+up",
      "MoveToBottomHalf": "alt+cmd+down",
      "MoveToCenterTop": "ctrl+cmd+up",
      "MoveToCenterBottom": "ctrl+cmd+down",
      "MoveToUpperLeft": "ctrl+cmd+left",
      "MoveToUpperRight": "ctrl+cmd+right",
      "MoveToLowerLeft": "ctrl+shift+cmd+left",
      "MoveToLowerRight": "ctrl+shift+cmd+right",
      "MoveToCenter": "alt+cmd+c",
      "MoveToFullscreen": "alt+cmd+f",
      "MakeLarger": "ctrl+alt+shift+right",
      "MakeSmaller": "ctrl+alt+shift+left",
      "MoveToNextThird": "ctrl+alt+right",
      "MoveToPreviousThird": "ctrl+alt+left",
      "MoveToLeftSixty": "ctrl+alt+cmd+6",
      "MoveToRightForty": "ctrl+alt+cmd+4",
      "MoveToCenterSeventy": "ctrl+alt+cmd+c",
      "MoveToReadingColumn": "ctrl+alt+cmd+r",
      "MoveToCustom1": "",
      "MoveToCustom2": "",
      "MoveToCustom3": "",
      "MoveToNextDisplay": "ctrl+alt+cmd+right",
      "MoveToPreviousDisplay": "ctrl+alt+cmd+left",
      "RestoreWorkspace1": "ctrl+alt+cmd+1",
      "RestoreWorkspace2": "ctrl+alt+cmd+2",
      "RestoreWorkspace3": "ctrl+alt+cmd+3",
      "SaveWorkspace1": "ctrl+alt+shift+cmd+1",
      "SaveWorkspace2": "ctrl+alt+shift+cmd+2",
      "SaveWorkspace3": "ctrl+alt+shift+cmd+3",
      "FocusLeft": "ctrl+shift+left",
      "FocusRight": "ctrl+shift+right",
      "FocusUp": "ctrl+shift+up",
      "FocusDown": "ctrl+shift+down",
      "ShowLayoutPanel": "ctrl+alt+cmd+space",
      "ShowGridOverlay": "ctrl+alt+cmd+g",
      "UndoLastMove": "alt+cmd+z",
      "RedoLastMove": "alt+shift+cmd+z",
    ]
    let current = Dictionary(
      uniqueKeysWithValues: ShortcutCatalog.entries.map { ($0.shortcutName, $0.defaultKeyBinding ?? "") })
    XCTAssertEqual(current, shipped)
  }

  func testCommandNamesMatchWhatTheyDo() {
    for slot in 0..<3 {
      XCTAssertEqual(ShortcutCatalog.entry(named: "RestoreWorkspace\(slot + 1)")?.target, .command(.restoreWorkspace(slot)))
      XCTAssertEqual(ShortcutCatalog.entry(named: "SaveWorkspace\(slot + 1)")?.target, .command(.saveWorkspace(slot)))
    }
    XCTAssertEqual(ShortcutCatalog.entry(named: "UndoLastMove")?.target, .undo)
    XCTAssertEqual(ShortcutCatalog.entry(named: "RedoLastMove")?.target, .redo)
    XCTAssertEqual(ShortcutCatalog.entry(named: "FocusLeft")?.target, .command(.focus(.left)))
  }

  func testLooksUpByName() {
    XCTAssertEqual(ShortcutCatalog.entry(named: "MoveToLeftHalf")?.action, .leftHalf)
    XCTAssertNil(ShortcutCatalog.entry(named: "Nope"))
  }
}
