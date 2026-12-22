import XCTest

@testable import Lens

private final class InMemoryStorage: NSObject, LensShortcutStorageMigrationDestination {
  var shortcuts: [LensShortcut]?
  var isMigrationNeeded = false
  var storeCount = 0

  init(shortcuts: [LensShortcut]?) {
    self.shortcuts = shortcuts
  }

  func loadShortcuts(action: LensShortcutAction?) -> [LensShortcut]? {
    shortcuts
  }

  func storeShortcuts(_ shortcuts: [LensShortcut]) {
    storeCount += 1
    self.shortcuts = shortcuts
  }
}

final class LensShortcutStorageTests: XCTestCase {
  private var temporaryDirectory: URL!

  override func setUpWithError() throws {
    try super.setUpWithError()
    temporaryDirectory = FileManager.default.temporaryDirectory
      .appendingPathComponent("LensShortcutStorageTests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: true)
  }

  override func tearDownWithError() throws {
    try? FileManager.default.removeItem(at: temporaryDirectory)
    try super.tearDownWithError()
  }

  private func jsonStorage() -> LensShortcutJSONStorage {
    let fileURL = temporaryDirectory.appendingPathComponent("Shortcuts.json")
    return LensShortcutJSONStorage(fileURLProvider: { fileURL })
  }

  func testDefaultShortcutsCoverEveryShortcutName() {
    let shortcuts = LensDefaultShortcuts.shortcuts(action: nil)

    XCTAssertEqual(shortcuts.map { $0.shortcutName ?? "" }, ShortcutCatalog.entries.map(\.shortcutName))
    // Only shortcuts without a default key binding start out cleared.
    for (shortcut, entry) in zip(shortcuts, ShortcutCatalog.entries) {
      XCTAssertEqual(shortcut.isClearedShortcut(), entry.defaultKeyBinding == nil, entry.shortcutName)
    }
    // No two defaults share keys.
    let bound = shortcuts.filter { !$0.isClearedShortcut() }
    XCTAssertEqual(Set(bound.map { $0.shortcutKeyBinding ?? "" }).count, bound.count)
  }

  func testDefaultShortcutsRunTheGivenAction() {
    var triggered: [String] = []
    let shortcuts = LensDefaultShortcuts.shortcuts(action: { shortcut in
      triggered.append(shortcut.shortcutName ?? "")
    })

    shortcuts.first?.triggerShortcutAction()

    XCTAssertEqual(triggered, ["MoveToLeftHalf"])
  }

  func testFillingInMissingUsesDefaultsWhenNothingIsStored() {
    let shortcuts = LensDefaultShortcuts.fillingInMissing([], action: nil)

    XCTAssertEqual(shortcuts.map { $0.shortcutName ?? "" }, ShortcutCatalog.entries.map(\.shortcutName))
  }

  func testFillingInMissingAddsDefaultsForShortcutsNotStored() {
    let stored = [LensShortcut(shortcutName: "MoveToLeftHalf", shortcutKeyBinding: "ctrl+alt+h")]

    let shortcuts = LensDefaultShortcuts.fillingInMissing(stored, action: nil)
    let nextDisplay = shortcuts.first { $0.shortcutName == "MoveToNextDisplay" }

    XCTAssertEqual(Set(shortcuts.compactMap(\.shortcutName)), Set(ShortcutCatalog.entries.map(\.shortcutName)))
    XCTAssertEqual(shortcuts.first?.shortcutKeyBinding, "ctrl+alt+h")
    XCTAssertEqual(nextDisplay?.shortcutKeyBinding, "ctrl+alt+cmd+right")
  }

  func testFillingInMissingKeepsClearedShortcutsCleared() {
    let stored = [LensShortcut(shortcutName: "MoveToNextDisplay", shortcutKeyBinding: nil)]

    let shortcuts = LensDefaultShortcuts.fillingInMissing(stored, action: nil)

    XCTAssertEqual(shortcuts.filter { $0.shortcutName == "MoveToNextDisplay" }.count, 1)
    XCTAssertTrue(shortcuts.first { $0.shortcutName == "MoveToNextDisplay" }?.isClearedShortcut() ?? false)
  }

  func testRetiredCenterBandDefaultsMoveToCtrlCmd() {
    let stored = [
      LensShortcut(shortcutName: "MoveToCenterTop", shortcutKeyBinding: "ctrl+alt+cmd+up"),
      LensShortcut(shortcutName: "MoveToCenterBottom", shortcutKeyBinding: "ctrl+alt+cmd+down"),
      LensShortcut(shortcutName: "MoveToLeftHalf", shortcutKeyBinding: "alt+cmd+left"),
    ]

    let shortcuts = LensDefaultShortcuts.replacingRetiredDefaults(stored, action: nil)

    XCTAssertEqual(shortcuts.map { $0.shortcutKeyBinding ?? "" }, ["ctrl+cmd+up", "ctrl+cmd+down", "alt+cmd+left"])
  }

  func testRetiredDefaultsLeaveChangedOrClearedShortcutsAlone() {
    let stored = [
      LensShortcut(shortcutName: "MoveToCenterTop", shortcutKeyBinding: "ctrl+alt+shift+up"),
      LensShortcut(shortcutName: "MoveToCenterBottom", shortcutKeyBinding: nil),
    ]

    let shortcuts = LensDefaultShortcuts.replacingRetiredDefaults(stored, action: nil)

    XCTAssertEqual(shortcuts[0].shortcutKeyBinding, "ctrl+alt+shift+up")
    XCTAssertTrue(shortcuts[1].isClearedShortcut())
  }

  func testRetiredDefaultsNeverTakeKeysAnotherShortcutUses() {
    let stored = [
      LensShortcut(shortcutName: "MoveToCenterTop", shortcutKeyBinding: "ctrl+alt+cmd+up"),
      LensShortcut(shortcutName: "MoveToCenter", shortcutKeyBinding: "ctrl+cmd+up"),
    ]

    let shortcuts = LensDefaultShortcuts.replacingRetiredDefaults(stored, action: nil)

    XCTAssertEqual(shortcuts[0].shortcutKeyBinding, "ctrl+alt+cmd+up")
    XCTAssertEqual(shortcuts[1].shortcutKeyBinding, "ctrl+cmd+up")
  }

  func testFillingInMissingNeverTakesKeysAnotherShortcutUses() {
    let stored = [LensShortcut(shortcutName: "MoveToLeftHalf", shortcutKeyBinding: "ctrl+alt+cmd+right")]

    let shortcuts = LensDefaultShortcuts.fillingInMissing(stored, action: nil)

    XCTAssertTrue(shortcuts.first { $0.shortcutName == "MoveToNextDisplay" }?.isClearedShortcut() ?? false)
    XCTAssertEqual(shortcuts.first { $0.shortcutName == "MoveToPreviousDisplay" }?.shortcutKeyBinding, "ctrl+alt+cmd+left")
  }

  func testJSONStorageNeedsMigrationUntilItHasBeenWritten() {
    let storage = jsonStorage()
    XCTAssertTrue(storage.isMigrationNeeded)

    storage.storeShortcuts(LensDefaultShortcuts.shortcuts(action: nil))

    XCTAssertFalse(storage.isMigrationNeeded)
  }

  func testJSONStorageRoundTripsShortcuts() {
    let storage = jsonStorage()
    let cleared = LensShortcut(shortcutName: "MoveToCenter", shortcutKeyBinding: nil, shortcutAction: nil)
    let shortcuts = [cleared] + LensDefaultShortcuts.shortcuts(action: nil).dropFirst()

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

  func testJSONStorageKeepsACopyOfAFileItCannotRead() throws {
    let fileURL = temporaryDirectory.appendingPathComponent("Shortcuts.json")
    let copyURL = temporaryDirectory.appendingPathComponent("Shortcuts.unreadable.json")
    let storage = jsonStorage()

    // Valid JSON of the wrong shape, then a typo. The newest unreadable file is the one kept.
    for contents in ["{}", "[{\"shortcut_name\": \"MoveToCenter\",]"] {
      try Data(contents.utf8).write(to: fileURL)
      XCTAssertNil(storage.loadShortcuts(action: nil))
      storage.storeShortcuts(LensDefaultShortcuts.shortcuts(action: nil))

      XCTAssertEqual(try String(contentsOf: copyURL, encoding: .utf8), contents)
      XCTAssertEqual(storage.loadShortcuts(action: nil)?.count, ShortcutCatalog.entries.count)
    }
  }

  func testUserDefaultsStorageRoundTripsShortcuts() throws {
    let suiteName = "LensShortcutStorageTests-\(UUID().uuidString)"
    let userDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    defer { userDefaults.removePersistentDomain(forName: suiteName) }
    let storage = LensShortcutUserDefaultsStorage(userDefaults: userDefaults)
    let shortcuts = LensDefaultShortcuts.shortcuts(action: nil)

    storage.storeShortcuts(shortcuts)

    XCTAssertEqual(storage.loadShortcuts(action: nil), shortcuts)
  }

  func testMigratingStorageReadsTheLegacyStoreUntilMigrated() {
    let legacy = InMemoryStorage(shortcuts: LensDefaultShortcuts.shortcuts(action: nil))
    let destination = InMemoryStorage(shortcuts: nil)
    destination.isMigrationNeeded = true
    let storage = LensMigratingShortcutStorage(shortcutStorage: legacy, migrationDestination: destination)

    XCTAssertEqual(storage.loadShortcuts(action: nil)?.count, ShortcutCatalog.entries.count)

    destination.isMigrationNeeded = false
    XCTAssertNil(storage.loadShortcuts(action: nil))

    storage.storeShortcuts([])
    XCTAssertEqual(destination.storeCount, 1)
  }

  // MARK: - Settings folder migration

  private func withMigrationDefaults(_ body: (UserDefaults) throws -> Void) throws {
    let suiteName = "LensSettingsFolderTests-\(UUID().uuidString)"
    let userDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    defer { userDefaults.removePersistentDomain(forName: suiteName) }
    try body(userDefaults)
  }

  func testSettingsFolderMigrationCopiesOldFilesOnce() throws {
    try withMigrationDefaults { userDefaults in
      let fileManager = FileManager.default
      let legacy = temporaryDirectory.appendingPathComponent("Spectacle")
      let folder = temporaryDirectory.appendingPathComponent("Lens")
      try fileManager.createDirectory(at: legacy, withIntermediateDirectories: true)
      try Data("[1]".utf8).write(to: legacy.appendingPathComponent("Shortcuts.json"))
      try Data("[2]".utf8).write(to: legacy.appendingPathComponent("Workspaces.json"))

      LensSettingsFolder.migrate(applicationSupport: temporaryDirectory, userDefaults: userDefaults)

      XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent("Shortcuts.json")), Data("[1]".utf8))
      XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent("Workspaces.json")), Data("[2]".utf8))
      // The old folder is left as it was.
      XCTAssertTrue(fileManager.fileExists(atPath: legacy.appendingPathComponent("Shortcuts.json").path))

      // Once migrated, a file removed from the Lens folder stays removed.
      try fileManager.removeItem(at: folder.appendingPathComponent("Shortcuts.json"))
      LensSettingsFolder.migrate(applicationSupport: temporaryDirectory, userDefaults: userDefaults)
      XCTAssertFalse(fileManager.fileExists(atPath: folder.appendingPathComponent("Shortcuts.json").path))
    }
  }

  func testSettingsFolderMigrationKeepsExistingLensFiles() throws {
    try withMigrationDefaults { userDefaults in
      let legacy = temporaryDirectory.appendingPathComponent("Spectacle")
      let folder = temporaryDirectory.appendingPathComponent("Lens")
      try FileManager.default.createDirectory(at: legacy, withIntermediateDirectories: true)
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try Data("old".utf8).write(to: legacy.appendingPathComponent("Shortcuts.json"))
      try Data("new".utf8).write(to: folder.appendingPathComponent("Shortcuts.json"))

      LensSettingsFolder.migrate(applicationSupport: temporaryDirectory, userDefaults: userDefaults)

      XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent("Shortcuts.json")), Data("new".utf8))
    }
  }

  func testSettingsFolderMigrationWithNothingToCopy() throws {
    try withMigrationDefaults { userDefaults in
      LensSettingsFolder.migrate(applicationSupport: temporaryDirectory, userDefaults: userDefaults)

      XCTAssertFalse(FileManager.default.fileExists(atPath: temporaryDirectory.appendingPathComponent("Lens").path))
      XCTAssertTrue(userDefaults.bool(forKey: LensSettingsFolder.migratedDefaultsKey))
    }
  }

  func testSettingsFolderMigrationRenamesOldDefaultsKeys() throws {
    try withMigrationDefaults { userDefaults in
      userDefaults.set("dark", forKey: "SpectacleAppearance")
      userDefaults.set(false, forKey: "SpectacleSnapHUDEnabled")
      userDefaults.set(true, forKey: "SpectacleOnboardingCompleted")
      userDefaults.set(["a"], forKey: "SpectacleResizeSizes")
      userDefaults.set(["b"], forKey: ResizeSizePreference.defaultsKey)

      LensSettingsFolder.migrate(applicationSupport: temporaryDirectory, userDefaults: userDefaults)

      XCTAssertEqual(userDefaults.string(forKey: AppearancePreference.defaultsKey), "dark")
      XCTAssertEqual(userDefaults.object(forKey: LensSnapHUD.enabledDefaultsKey) as? Bool, false)
      XCTAssertTrue(userDefaults.bool(forKey: LensOnboardingWindowController.completedDefaultsKey))
      // A value already saved under the new key wins.
      XCTAssertEqual(userDefaults.stringArray(forKey: ResizeSizePreference.defaultsKey), ["b"])
      for key in LensSettingsFolder.renamedDefaultsKeys {
        XCTAssertNil(userDefaults.object(forKey: key.old), key.old)
      }
    }
  }
}
