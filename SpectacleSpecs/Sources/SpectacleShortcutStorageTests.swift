import XCTest

@testable import Spectacle

private final class InMemoryStorage: NSObject, SpectacleShortcutStorageMigrationDestination {
  var shortcuts: [SpectacleShortcut]?
  var isMigrationNeeded = false
  var storeCount = 0

  init(shortcuts: [SpectacleShortcut]?) {
    self.shortcuts = shortcuts
  }

  func loadShortcuts(action: SpectacleShortcutAction?) -> [SpectacleShortcut]? {
    shortcuts
  }

  func storeShortcuts(_ shortcuts: [SpectacleShortcut]) {
    storeCount += 1
    self.shortcuts = shortcuts
  }
}

final class SpectacleShortcutStorageTests: XCTestCase {
  private var temporaryDirectory: URL!

  override func setUpWithError() throws {
    try super.setUpWithError()
    temporaryDirectory = FileManager.default.temporaryDirectory
      .appendingPathComponent("SpectacleShortcutStorageTests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: true)
  }

  override func tearDownWithError() throws {
    try? FileManager.default.removeItem(at: temporaryDirectory)
    try super.tearDownWithError()
  }

  private func jsonStorage() -> SpectacleShortcutJSONStorage {
    let fileURL = temporaryDirectory.appendingPathComponent("Shortcuts.json")
    return SpectacleShortcutJSONStorage(fileURLProvider: { fileURL })
  }

  func testDefaultShortcutsCoverEveryShortcutName() {
    let shortcuts = SpectacleDefaultShortcuts.shortcuts(action: nil)

    XCTAssertEqual(shortcuts.map { $0.shortcutName ?? "" }, SpectacleShortcutNames.all)
    // Only shortcuts without a default key binding start out cleared.
    for (shortcut, entry) in zip(shortcuts, SpectacleDefaultShortcuts.keyBindings) {
      XCTAssertEqual(shortcut.isClearedShortcut(), entry.keyBinding == nil, entry.name)
    }
    // No two defaults share keys.
    let bound = shortcuts.filter { !$0.isClearedShortcut() }
    XCTAssertEqual(Set(bound.map { $0.shortcutKeyBinding ?? "" }).count, bound.count)
  }

  func testDefaultShortcutsRunTheGivenAction() {
    var triggered: [String] = []
    let shortcuts = SpectacleDefaultShortcuts.shortcuts(action: { shortcut in
      triggered.append(shortcut.shortcutName ?? "")
    })

    shortcuts.first?.triggerShortcutAction()

    XCTAssertEqual(triggered, ["MoveToCenter"])
  }

  func testFillingInMissingUsesDefaultsWhenNothingIsStored() {
    let shortcuts = SpectacleDefaultShortcuts.fillingInMissing([], action: nil)

    XCTAssertEqual(shortcuts.map { $0.shortcutName ?? "" }, SpectacleShortcutNames.all)
  }

  func testFillingInMissingAddsDefaultsForShortcutsNotStored() {
    let stored = [SpectacleShortcut(shortcutName: "MoveToLeftHalf", shortcutKeyBinding: "ctrl+alt+h")]

    let shortcuts = SpectacleDefaultShortcuts.fillingInMissing(stored, action: nil)
    let nextDisplay = shortcuts.first { $0.shortcutName == "MoveToNextDisplay" }

    XCTAssertEqual(Set(shortcuts.compactMap(\.shortcutName)), Set(SpectacleShortcutNames.all))
    XCTAssertEqual(shortcuts.first?.shortcutKeyBinding, "ctrl+alt+h")
    XCTAssertEqual(nextDisplay?.shortcutKeyBinding, "ctrl+alt+cmd+right")
  }

  func testFillingInMissingKeepsClearedShortcutsCleared() {
    let stored = [SpectacleShortcut(shortcutName: "MoveToNextDisplay", shortcutKeyBinding: nil)]

    let shortcuts = SpectacleDefaultShortcuts.fillingInMissing(stored, action: nil)

    XCTAssertEqual(shortcuts.filter { $0.shortcutName == "MoveToNextDisplay" }.count, 1)
    XCTAssertTrue(shortcuts.first { $0.shortcutName == "MoveToNextDisplay" }?.isClearedShortcut() ?? false)
  }

  func testFillingInMissingNeverTakesKeysAnotherShortcutUses() {
    let stored = [SpectacleShortcut(shortcutName: "MoveToLeftHalf", shortcutKeyBinding: "ctrl+alt+cmd+right")]

    let shortcuts = SpectacleDefaultShortcuts.fillingInMissing(stored, action: nil)

    XCTAssertTrue(shortcuts.first { $0.shortcutName == "MoveToNextDisplay" }?.isClearedShortcut() ?? false)
    XCTAssertEqual(shortcuts.first { $0.shortcutName == "MoveToPreviousDisplay" }?.shortcutKeyBinding, "ctrl+alt+cmd+left")
  }

  func testJSONStorageNeedsMigrationUntilItHasBeenWritten() {
    let storage = jsonStorage()
    XCTAssertTrue(storage.isMigrationNeeded)

    storage.storeShortcuts(SpectacleDefaultShortcuts.shortcuts(action: nil))

    XCTAssertFalse(storage.isMigrationNeeded)
  }

  func testJSONStorageRoundTripsShortcuts() {
    let storage = jsonStorage()
    let cleared = SpectacleShortcut(shortcutName: "MoveToCenter", shortcutKeyBinding: nil, shortcutAction: nil)
    let shortcuts = [cleared] + SpectacleDefaultShortcuts.shortcuts(action: nil).dropFirst()

    storage.storeShortcuts(shortcuts)
    let loaded = storage.loadShortcuts(action: nil) ?? []

    XCTAssertEqual(loaded.map { $0.shortcutName ?? "" }, shortcuts.map { $0.shortcutName ?? "" })
    XCTAssertEqual(loaded, shortcuts)
    XCTAssertTrue(loaded[0].isClearedShortcut())
  }

  func testJSONStorageLoadsNothingFromAMissingOrBrokenFile() throws {
    let storage = jsonStorage()
    XCTAssertNil(storage.loadShortcuts(action: nil))

    try Data("not json".utf8).write(to: temporaryDirectory.appendingPathComponent("Shortcuts.json"))

    XCTAssertNil(storage.loadShortcuts(action: nil))
  }

  func testUserDefaultsStorageRoundTripsShortcuts() throws {
    let suiteName = "SpectacleShortcutStorageTests-\(UUID().uuidString)"
    let userDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    defer { userDefaults.removePersistentDomain(forName: suiteName) }
    let storage = SpectacleShortcutUserDefaultsStorage(userDefaults: userDefaults)
    let shortcuts = SpectacleDefaultShortcuts.shortcuts(action: nil)

    storage.storeShortcuts(shortcuts)

    XCTAssertEqual(storage.loadShortcuts(action: nil), shortcuts)
  }

  func testMigratingStorageReadsTheLegacyStoreUntilMigrated() {
    let legacy = InMemoryStorage(shortcuts: SpectacleDefaultShortcuts.shortcuts(action: nil))
    let destination = InMemoryStorage(shortcuts: nil)
    destination.isMigrationNeeded = true
    let storage = SpectacleMigratingShortcutStorage(shortcutStorage: legacy, migrationDestination: destination)

    XCTAssertEqual(storage.loadShortcuts(action: nil)?.count, SpectacleShortcutNames.all.count)

    destination.isMigrationNeeded = false
    XCTAssertNil(storage.loadShortcuts(action: nil))

    storage.storeShortcuts([])
    XCTAssertEqual(destination.storeCount, 1)
  }
}
