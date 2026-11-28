import AppKit
import Carbon
import XCTest

@testable import Spectacle

final class SpectacleShortcutTests: XCTestCase {
  private let optionCommand = NSEvent.ModifierFlags([.option, .command]).rawValue

  private func optionCommandC(name: String? = "MoveToCenter") -> SpectacleShortcut {
    SpectacleShortcut(shortcutName: name, shortcutKeyCode: kVK_ANSI_C, shortcutModifiers: optionCommand)
  }

  func testBeInitializedWithAKeyBinding() {
    let shortcut = SpectacleShortcut(shortcutName: "MoveToCenter", shortcutKeyBinding: "option+command+c")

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
    let shortcut = SpectacleShortcut(
      shortcutName: "MoveToCenter", shortcutKeyCode: kVK_ANSI_C, shortcutModifiers: optionCommand,
      shortcutAction: { _ in shortcutActionTriggered = true })

    shortcut.triggerShortcutAction()

    XCTAssertTrue(shortcutActionTriggered)
  }

  func testDetermineIfTheShortcutIsCleared() {
    XCTAssertTrue(SpectacleShortcut(shortcutName: nil, shortcutKeyBinding: nil).isClearedShortcut())
    XCTAssertTrue(SpectacleShortcut(shortcutName: nil, shortcutKeyBinding: "").isClearedShortcut())
    XCTAssertTrue(SpectacleShortcut(shortcutName: nil, shortcutKeyCode: -1, shortcutModifiers: 0).isClearedShortcut())
    XCTAssertTrue(
      SpectacleShortcut(shortcutName: "MoveToCenter", shortcutKeyCode: -1, shortcutModifiers: 0).isClearedShortcut())
    XCTAssertFalse(optionCommandC().isClearedShortcut())
  }

  func testProvideADisplayString() {
    XCTAssertEqual(optionCommandC().displayString(), "⌥⌘C")
  }

  func testProvideAKeyBinding() {
    XCTAssertEqual(
      SpectacleShortcut(shortcutName: "MoveToCenter", shortcutKeyBinding: "alt+cmd+c").shortcutKeyBinding, "alt+cmd+c")
  }

  func testProvideTheWindowAction() {
    XCTAssertEqual(optionCommandC().windowAction, WindowAction.center.rawValue)
    XCTAssertEqual(optionCommandC(name: "UndoLastMove").windowAction, SpectacleWindowPositionManager.undoAction)
    XCTAssertEqual(optionCommandC(name: "Unknown").windowAction, SpectacleShortcut.noWindowAction)
    XCTAssertEqual(optionCommandC(name: nil).windowAction, SpectacleShortcut.noWindowAction)
  }

  func testEveryShortcutNameHasAWindowAction() {
    for name in SpectacleShortcutNames.all {
      XCTAssertNotEqual(optionCommandC(name: name).windowAction, SpectacleShortcut.noWindowAction, name)
    }
  }

  func testSupportEquality() {
    XCTAssertEqual(optionCommandC(), optionCommandC())
    XCTAssertEqual(optionCommandC(), optionCommandC(name: nil))
    XCTAssertEqual(optionCommandC().hash, optionCommandC(name: nil).hash)
    XCTAssertNotEqual(optionCommandC(), SpectacleShortcut(shortcutName: nil, shortcutKeyCode: -1, shortcutModifiers: 0))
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

    let data = SpectacleShortcutUserDefaultsStorage.archiveShortcut(shortcut)
    let unarchived = try XCTUnwrap(SpectacleShortcutUserDefaultsStorage.unarchiveShortcut(data))

    XCTAssertEqual(unarchived, shortcut)
    XCTAssertEqual(unarchived.shortcutName, "MoveToCenter")
  }
}
