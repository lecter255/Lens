import Carbon
import XCTest

@testable import Lens

/// The settings window's shortcuts, with the real shortcut manager behind them.
final class LensPreferencesControllerTests: XCTestCase {
  private var registrar: FakeHotKeyRegistrar!
  private var storage: RecordingStorage!
  private var manager: LensShortcutManager!
  private var controller: LensPreferencesController!
  private var performed: [(name: String?, keyCode: Int)] = []

  override func setUp() {
    super.setUp()
    registrar = FakeHotKeyRegistrar()
    storage = RecordingStorage()
    manager = LensShortcutManager(shortcutStorage: storage, hotKeyRegistrar: registrar)
    performed = []
    // The app creates the settings window before it loads the shortcuts, so do the same here.
    controller = LensPreferencesController(shortcutManager: manager)
    manager.manageShortcuts(LensDefaultShortcuts.shortcuts(action: { [weak self] shortcut in
      self?.performed.append((shortcut.shortcutName, shortcut.shortcutKeyCode))
    }))
  }

  private func recorder(_ name: String) throws -> LensShortcutRecorder {
    try XCTUnwrap(controller.shortcutRecorders[name])
  }

  func testRecordersShowTheCurrentKeysFromTheStart() throws {
    XCTAssertEqual(try recorder("MoveToCenterTop").shortcut?.shortcutKeyBinding, "ctrl+cmd+up")
    XCTAssertEqual(try recorder("MoveToLeftHalf").shortcut?.shortcutKeyBinding, "alt+cmd+left")
    XCTAssertNil(try recorder("MoveToCustom1").shortcut)
  }

  func testRecordersFollowChangesMadeElsewhere() throws {
    manager.updateShortcut(LensShortcut(shortcutName: "MoveToLeftHalf", shortcutKeyBinding: "ctrl+alt+h"))
    XCTAssertEqual(try recorder("MoveToLeftHalf").shortcut?.shortcutKeyBinding, "ctrl+alt+h")

    manager.clearShortcut(LensShortcut(shortcutName: "MoveToLeftHalf", shortcutKeyBinding: nil))
    XCTAssertNil(try recorder("MoveToLeftHalf").shortcut)
  }

  // Center Top and Center Bottom sessions follow the arrow keys, which only works if the action a
  // shortcut runs is told which key was pressed, before and after its keys are changed.
  func testARecordedShortcutKeepsTheActionItWasSetUpWith() throws {
    let newShortcut = LensShortcut(shortcutName: "MoveToCenterTop", shortcutKeyBinding: "ctrl+shift+cmd+up")

    controller.shortcutRecorder(try recorder("MoveToCenterTop"), didReceiveNewShortcut: newShortcut)
    registrar.press(keyCode: kVK_UpArrow)

    let press = try XCTUnwrap(performed.first { $0.name == "MoveToCenterTop" })
    XCTAssertEqual(press.keyCode, kVK_UpArrow)
    XCTAssertEqual(storage.stored.first { $0.shortcutName == "MoveToCenterTop" }?.shortcutKeyBinding, "ctrl+shift+cmd+up")
  }

  func testRestoringDefaultsBringsBackKeysAndKeepsActions() throws {
    // Left and right trade keys, so restoring them has to give both back before taking either.
    manager.updateShortcuts([
      LensShortcut(shortcutName: "MoveToLeftHalf", shortcutKeyBinding: "alt+cmd+right"),
      LensShortcut(shortcutName: "MoveToRightHalf", shortcutKeyBinding: "alt+cmd+left"),
    ])
    manager.clearShortcut(LensShortcut(shortcutName: "MoveToCenter", shortcutKeyBinding: nil))

    controller.restoreDefaultShortcuts()

    XCTAssertEqual(
      manager.shortcuts().map { $0.shortcutKeyBinding },
      LensDefaultShortcuts.shortcuts(action: nil).map { $0.shortcutKeyBinding })
    registrar.press(keyCode: kVK_ANSI_F)
    XCTAssertEqual(performed.first?.name, "MoveToFullscreen")
  }

  func testClearingInSettingsRemovesTheKeys() throws {
    let recorder = try self.recorder("MoveToFullscreen")

    controller.shortcutRecorder(recorder, didClearExistingShortcut: try XCTUnwrap(recorder.shortcut))
    registrar.press(keyCode: kVK_ANSI_F)

    XCTAssertTrue(performed.isEmpty)
    XCTAssertNil(recorder.shortcut)
  }
}
