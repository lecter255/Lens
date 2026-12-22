import Carbon
import XCTest

@testable import Lens

private final class FakeHotKeyRegistrar: LensHotKeyRegistrar {
  var hotKeyPressed: ((UInt32) -> Void)?
  var registered: [UInt32: (keyCode: Int, modifiers: UInt)] = [:]
  var refusedKeyCodes: Set<Int> = []

  func registerHotKey(keyCode: Int, modifiers: UInt, id: UInt32) -> Bool {
    guard !refusedKeyCodes.contains(keyCode) else {
      return false
    }
    registered[id] = (keyCode, modifiers)
    return true
  }

  func unregisterHotKey(id: UInt32) -> Bool {
    registered[id] = nil
    return true
  }

  func press(keyCode: Int) {
    for (id, hotKey) in registered where hotKey.keyCode == keyCode {
      hotKeyPressed?(id)
    }
  }
}

private final class RecordingStorage: NSObject, LensShortcutStorage {
  var stored: [LensShortcut] = []

  func loadShortcuts(action: LensShortcutAction?) -> [LensShortcut]? {
    stored
  }

  func storeShortcuts(_ shortcuts: [LensShortcut]) {
    stored = shortcuts
  }
}

final class LensShortcutManagerTests: XCTestCase {
  private var registrar: FakeHotKeyRegistrar!
  private var storage: RecordingStorage!
  private var manager: LensShortcutManager!
  private var triggered: [String] = []

  override func setUp() {
    super.setUp()
    registrar = FakeHotKeyRegistrar()
    storage = RecordingStorage()
    manager = LensShortcutManager(shortcutStorage: storage, hotKeyRegistrar: registrar)
    triggered = []
  }

  private func shortcut(_ name: String, _ keyBinding: String?, withAction: Bool = true) -> LensShortcut {
    var action: LensShortcutAction?
    if withAction {
      action = { [weak self] shortcut in self?.triggered.append(shortcut.shortcutName ?? "") }
    }
    return LensShortcut(shortcutName: name, shortcutKeyBinding: keyBinding, shortcutAction: action)
  }

  func testManagingShortcutsRegistersHotKeysAndStoresThem() {
    manager.manageShortcuts([shortcut("MoveToLeftHalf", "alt+cmd+left"), shortcut("MoveToCenter", nil)])

    XCTAssertEqual(registrar.registered.count, 1)
    XCTAssertEqual(registrar.registered.values.first?.keyCode, kVK_LeftArrow)
    XCTAssertEqual(registrar.registered.values.first?.modifiers, UInt(optionKey | cmdKey))
    XCTAssertEqual(storage.stored.map { $0.shortcutName ?? "" }, ["MoveToLeftHalf", "MoveToCenter"])
  }

  func testAShortcutNameIsOnlyManagedOnce() {
    manager.manageShortcuts([shortcut("MoveToLeftHalf", "alt+cmd+left")])
    manager.manageShortcuts([shortcut("MoveToLeftHalf", "alt+cmd+right")])

    XCTAssertEqual(manager.shortcuts().count, 1)
    XCTAssertEqual(manager.shortcut(forShortcutName: "MoveToLeftHalf")?.shortcutKeyBinding, "alt+cmd+left")
  }

  func testPressingAHotKeyRunsTheShortcutsAction() {
    manager.manageShortcuts([shortcut("MoveToLeftHalf", "alt+cmd+left"), shortcut("MoveToRightHalf", "alt+cmd+right")])

    registrar.press(keyCode: kVK_RightArrow)

    XCTAssertEqual(triggered, ["MoveToRightHalf"])
  }

  func testSessionKeysTakeOnlyArrowsNoShortcutUses() {
    manager.manageShortcuts([shortcut("MoveToCenterTop", "ctrl+cmd+up"), shortcut("MoveToUpperLeft", "ctrl+cmd+left")])
    var pressed: [Int] = []
    manager.sessionKeyPressed = { pressed.append($0) }

    manager.beginSessionKeys(modifiers: UInt(controlKey | cmdKey))

    // Up and left belong to shortcuts already; right and down are held for the session.
    XCTAssertEqual(registrar.registered.count, 4)
    registrar.press(keyCode: kVK_RightArrow)
    registrar.press(keyCode: kVK_LeftArrow)
    XCTAssertEqual(pressed, [kVK_RightArrow])
    XCTAssertEqual(triggered, ["MoveToUpperLeft"])

    manager.endSessionKeys()
    XCTAssertEqual(registrar.registered.count, 2)
    registrar.press(keyCode: kVK_RightArrow)
    XCTAssertEqual(pressed, [kVK_RightArrow])
  }

  func testUnregisteringShortcutsGivesBackSessionKeys() {
    manager.manageShortcuts([shortcut("MoveToCenterTop", "ctrl+cmd+up")])
    manager.beginSessionKeys(modifiers: UInt(controlKey | cmdKey))
    XCTAssertEqual(registrar.registered.count, 4)

    manager.unregisterShortcuts()

    XCTAssertTrue(registrar.registered.isEmpty)
  }

  func testUpdatingAShortcutMovesItsHotKeyAndKeepsItsAction() {
    manager.manageShortcuts([shortcut("MoveToLeftHalf", "alt+cmd+left")])

    manager.updateShortcut(shortcut("MoveToLeftHalf", "ctrl+alt+h", withAction: false))
    registrar.press(keyCode: kVK_ANSI_H)
    registrar.press(keyCode: kVK_LeftArrow)

    XCTAssertEqual(registrar.registered.count, 1)
    XCTAssertEqual(triggered, ["MoveToLeftHalf"])
    XCTAssertEqual(storage.stored.first?.shortcutKeyBinding, "ctrl+alt+h")
  }

  func testUpdatingAnUnknownShortcutDoesNothing() {
    manager.manageShortcuts([shortcut("MoveToLeftHalf", "alt+cmd+left")])

    manager.updateShortcut(shortcut("Unknown", "ctrl+alt+h"))

    XCTAssertEqual(manager.shortcuts().map { $0.shortcutName ?? "" }, ["MoveToLeftHalf"])
  }

  func testClearingAShortcutUnregistersItsHotKey() {
    manager.manageShortcuts([shortcut("MoveToLeftHalf", "alt+cmd+left")])

    manager.clearShortcut(shortcut("MoveToLeftHalf", "alt+cmd+left"))

    XCTAssertTrue(registrar.registered.isEmpty)
    XCTAssertNil(manager.shortcut(forShortcutName: "MoveToLeftHalf"))
    XCTAssertEqual(storage.stored.first?.isClearedShortcut(), true)
  }

  func testAShortcutTheSystemRefusesIsCleared() {
    registrar.refusedKeyCodes = [kVK_LeftArrow]

    manager.manageShortcuts([shortcut("MoveToLeftHalf", "alt+cmd+left")])

    XCTAssertNil(manager.shortcut(forShortcutName: "MoveToLeftHalf"))
  }

  func testDisabledShortcutsAreRegisteredWhenEnabledAgain() {
    manager.manageShortcuts([shortcut("MoveToLeftHalf", "alt+cmd+left")])

    manager.unregisterShortcuts()
    XCTAssertTrue(registrar.registered.isEmpty)

    manager.updateShortcut(shortcut("MoveToLeftHalf", "ctrl+alt+h"))
    manager.manageShortcuts([shortcut("MoveToRightHalf", "alt+cmd+right")])
    XCTAssertTrue(registrar.registered.isEmpty)

    manager.registerShortcuts()
    XCTAssertEqual(Set(registrar.registered.values.map { $0.keyCode }), [kVK_ANSI_H, kVK_RightArrow])
  }

  func testFindsShortcutsByTheirKeys() {
    manager.manageShortcuts([shortcut("MoveToLeftHalf", "alt+cmd+left")])

    XCTAssertTrue(manager.doesShortcutExist(shortcut("Other", "alt+cmd+left")))
    XCTAssertFalse(manager.doesShortcutExist(shortcut("Other", "alt+cmd+right")))
  }

  func testValidationRejectsShortcutsAlreadyInUse() {
    manager.manageShortcuts([shortcut("MoveToLeftHalf", "alt+cmd+left")])
    let validation = LensShortcutValidation(
      shortcutManager: manager, validators: [LensRegisteredShortcutValidator()], systemShortcuts: { [] })

    XCTAssertThrowsError(try validation.validate(shortcut("MoveToRightHalf", "alt+cmd+left")))
    XCTAssertNoThrow(try validation.validate(shortcut("MoveToRightHalf", "alt+cmd+right")))
  }

  func testValidationRejectsSystemWideShortcuts() {
    let validation = LensShortcutValidation(
      shortcutManager: manager, validators: [],
      systemShortcuts: { [(keyCode: kVK_Space, modifiers: UInt(cmdKey))] })

    XCTAssertThrowsError(try validation.validate(shortcut("MoveToCenter", "cmd+space")))
    XCTAssertNoThrow(try validation.validate(shortcut("MoveToCenter", "alt+cmd+space")))
  }
}
