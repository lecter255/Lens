import AppKit
import Carbon
import XCTest

@testable import Lens

final class LensShortcutTests: XCTestCase {
  private let optionCommand = NSEvent.ModifierFlags([.option, .command]).rawValue

  private func optionCommandC(name: String? = "MoveToCenter") -> LensShortcut {
    LensShortcut(shortcutName: name, shortcutKeyCode: kVK_ANSI_C, shortcutModifiers: optionCommand)
  }

  func testBeInitializedWithAKeyBinding() {
    let shortcut = LensShortcut(shortcutName: "MoveToCenter", shortcutKeyBinding: "option+command+c")

    XCTAssertEqual(shortcut.shortcutKeyCode, kVK_ANSI_C)
    XCTAssertEqual(shortcut.shortcutModifiers, UInt(optionKey | cmdKey))
  }

  func testStoreCocoaModifiersAsCarbonModifiers() {
    XCTAssertEqual(optionCommandC().shortcutModifiers, UInt(optionKey | cmdKey))
  }

  func testBeCopiedWithANewShortcutAction() {
    let shortcut = optionCommandC()

    XCTAssertNil(shortcut.shortcutAction)
    XCTAssertNotNil(shortcut.copy(shortcutAction: { _ in }).shortcutAction)
  }

  func testTriggerShortcutActions() {
    var shortcutActionTriggered = false
    let shortcut = LensShortcut(
      shortcutName: "MoveToCenter", shortcutKeyCode: kVK_ANSI_C, shortcutModifiers: optionCommand,
      shortcutAction: { _ in shortcutActionTriggered = true })

    shortcut.triggerShortcutAction()

    XCTAssertTrue(shortcutActionTriggered)
  }

  func testDetermineIfTheShortcutIsCleared() {
    XCTAssertTrue(LensShortcut(shortcutName: nil, shortcutKeyBinding: nil).isClearedShortcut())
    XCTAssertTrue(LensShortcut(shortcutName: nil, shortcutKeyBinding: "").isClearedShortcut())
    XCTAssertTrue(LensShortcut(shortcutName: nil, shortcutKeyCode: -1, shortcutModifiers: 0).isClearedShortcut())
    XCTAssertTrue(
      LensShortcut(shortcutName: "MoveToCenter", shortcutKeyCode: -1, shortcutModifiers: 0).isClearedShortcut())
    XCTAssertFalse(optionCommandC().isClearedShortcut())
  }

  func testProvideADisplayString() {
    XCTAssertEqual(optionCommandC().displayString(), "⌥⌘C")
  }

  func testProvideAKeyBinding() {
    XCTAssertEqual(
      LensShortcut(shortcutName: "MoveToCenter", shortcutKeyBinding: "alt+cmd+c").shortcutKeyBinding, "alt+cmd+c")
  }

  func testProvideTheWindowAction() {
    XCTAssertEqual(optionCommandC().windowAction, WindowAction.center.rawValue)
    XCTAssertEqual(optionCommandC(name: "UndoLastMove").windowAction, LensWindowPositionManager.undoAction)
    XCTAssertEqual(optionCommandC(name: "Unknown").windowAction, LensShortcut.noWindowAction)
    XCTAssertEqual(optionCommandC(name: nil).windowAction, LensShortcut.noWindowAction)
  }

  func testEveryShortcutNameHasAWindowAction() {
    for name in LensShortcutNames.all {
      XCTAssertNotEqual(optionCommandC(name: name).windowAction, LensShortcut.noWindowAction, name)
    }
  }

  func testSupportEquality() {
    XCTAssertEqual(optionCommandC(), optionCommandC())
    XCTAssertEqual(optionCommandC(), optionCommandC(name: nil))
    XCTAssertEqual(optionCommandC().hash, optionCommandC(name: nil).hash)
    XCTAssertNotEqual(optionCommandC(), LensShortcut(shortcutName: nil, shortcutKeyCode: -1, shortcutModifiers: 0))
  }

  // containsModifiers(_:) is an exact match (it is used to detect clashes with system-wide
  // shortcuts, where ⌘Space and ⌥⌘Space don't conflict).
  func testDetermineIfTheShortcutHasExactlyTheGivenModifiers() {
    let shortcut = optionCommandC()

    XCTAssertFalse(shortcut.containsModifiers(NSEvent.ModifierFlags.option.rawValue))
    XCTAssertTrue(shortcut.containsModifiers(optionCommand))
    XCTAssertFalse(shortcut.containsModifiers(NSEvent.ModifierFlags.control.rawValue))
  }

  func testRoundTripThroughAKeyedArchive() throws {
    let shortcut = optionCommandC()

    let data = LensShortcutUserDefaultsStorage.archiveShortcut(shortcut)
    let unarchived = try XCTUnwrap(LensShortcutUserDefaultsStorage.unarchiveShortcut(data))

    XCTAssertEqual(unarchived, shortcut)
    XCTAssertEqual(unarchived.shortcutName, "MoveToCenter")
  }
}
