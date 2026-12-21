import XCTest

@testable import LensCore

final class ShortcutCatalogTests: XCTestCase {
  func testListsEveryActionOnceAndUndoRedo() {
    let entries = ShortcutCatalog.entries
    XCTAssertEqual(entries.count, WindowAction.allCases.count + ShortcutCatalog.commandEntries.count)
    XCTAssertTrue(ShortcutCatalog.commandEntries.map(\.shortcutName).starts(with: ["UndoLastMove", "RedoLastMove"]))
    XCTAssertEqual(Set(entries.map(\.shortcutName)).count, entries.count)
    XCTAssertEqual(Set(entries.compactMap(\.action)), Set(WindowAction.allCases))
  }

  func testMatchesTheAppsStoredShortcutNames() {
    // The names the app stores shortcuts under (LensDefaultShortcutHelpers.m).
    let stored: Set<String> = [
      "MoveToCenter", "MoveToFullscreen", "MoveToLeftHalf", "MoveToRightHalf", "MoveToTopHalf",
      "MoveToBottomHalf", "MoveToCenterTop", "MoveToCenterBottom", "MoveToUpperLeft", "MoveToLowerLeft", "MoveToUpperRight", "MoveToLowerRight",
      "MoveToNextDisplay", "MoveToPreviousDisplay", "MoveToNextThird", "MoveToPreviousThird",
      "MakeLarger", "MakeSmaller", "UndoLastMove", "RedoLastMove",
      "MoveToLeftSixty", "MoveToRightForty", "MoveToCenterSeventy", "MoveToReadingColumn",
      "MoveToCustom1", "MoveToCustom2", "MoveToCustom3", "ShowLayoutPanel",
      "RestoreWorkspace1", "RestoreWorkspace2", "RestoreWorkspace3",
      "SaveWorkspace1", "SaveWorkspace2", "SaveWorkspace3", "ShowGridOverlay",
      "FocusLeft", "FocusRight", "FocusUp", "FocusDown",
    ]
    XCTAssertEqual(Set(ShortcutCatalog.entries.map(\.shortcutName)), stored)
  }

  func testLooksUpByName() {
    XCTAssertEqual(ShortcutCatalog.entry(named: "MoveToLeftHalf")?.action, .leftHalf)
    XCTAssertNil(ShortcutCatalog.entry(named: "Nope"))
  }
}
