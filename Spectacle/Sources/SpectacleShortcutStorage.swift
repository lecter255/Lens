import Foundation

/// Loads and saves the user's shortcuts. Loading attaches `action` to each shortcut, to run when
/// its keys are pressed.
@objc(SpectacleShortcutStorage)
protocol SpectacleShortcutStorage: NSObjectProtocol {
  /// The stored shortcuts, or nil (or an empty list) if none are stored.
  @objc(loadShortcutsWithAction:)
  func loadShortcuts(action: SpectacleShortcutAction?) -> [SpectacleShortcut]?

  @objc(storeShortcuts:)
  func storeShortcuts(_ shortcuts: [SpectacleShortcut])
}

/// A storage that can take over from an older one, once it holds shortcuts of its own.
protocol SpectacleShortcutStorageMigrationDestination: SpectacleShortcutStorage {
  var isMigrationNeeded: Bool { get }
}

/// The shortcut names Lens knows, in the order the settings window lists them.
enum SpectacleShortcutNames {
  static let all = [
    "MoveToCenter",
    "MoveToFullscreen",
    "MoveToLeftHalf",
    "MoveToRightHalf",
    "MoveToTopHalf",
    "MoveToBottomHalf",
    "MoveToUpperLeft",
    "MoveToLowerLeft",
    "MoveToUpperRight",
    "MoveToLowerRight",
    "MoveToNextDisplay",
    "MoveToPreviousDisplay",
    "MoveToNextThird",
    "MoveToPreviousThird",
    "MakeLarger",
    "MakeSmaller",
    "UndoLastMove",
    "RedoLastMove",
    "MoveToLeftSixty",
    "MoveToRightForty",
    "MoveToCenterSeventy",
    "MoveToReadingColumn",
    "MoveToCustom1",
    "MoveToCustom2",
    "MoveToCustom3",
    "ShowLayoutPanel",
    "RestoreWorkspace1",
    "RestoreWorkspace2",
    "RestoreWorkspace3",
    "SaveWorkspace1",
    "SaveWorkspace2",
    "SaveWorkspace3",
    "ShowGridOverlay",
    "FocusLeft",
    "FocusRight",
    "FocusUp",
    "FocusDown",
  ]
}

/// Reads shortcuts from the legacy store until the new one has been written, then uses only the
/// new one. Saving always goes to the new store, which completes the migration.
@objc(SpectacleMigratingShortcutStorage)
final class SpectacleMigratingShortcutStorage: NSObject, SpectacleShortcutStorage {
  private let shortcutStorage: SpectacleShortcutStorage
  private let migrationDestination: SpectacleShortcutStorageMigrationDestination

  init(shortcutStorage: SpectacleShortcutStorage, migrationDestination: SpectacleShortcutStorageMigrationDestination) {
    self.shortcutStorage = shortcutStorage
    self.migrationDestination = migrationDestination
    super.init()
  }

  /// The app's storage: shortcuts in `Shortcuts.json`, migrated from user defaults on first launch.
  @objc static func standard() -> SpectacleMigratingShortcutStorage {
    SpectacleMigratingShortcutStorage(
      shortcutStorage: SpectacleShortcutUserDefaultsStorage(),
      migrationDestination: SpectacleShortcutJSONStorage())
  }

  func loadShortcuts(action: SpectacleShortcutAction?) -> [SpectacleShortcut]? {
    migrationDestination.isMigrationNeeded
      ? shortcutStorage.loadShortcuts(action: action)
      : migrationDestination.loadShortcuts(action: action)
  }

  func storeShortcuts(_ shortcuts: [SpectacleShortcut]) {
    migrationDestination.storeShortcuts(shortcuts)
  }
}

/// Shortcuts in `~/Library/Application Support/Spectacle/Shortcuts.json`, as a list of
/// `{"shortcut_name": …, "shortcut_key_binding": …}` objects. A cleared shortcut has a null key
/// binding. The folder keeps the Spectacle name so existing settings carry over.
@objc(SpectacleShortcutJSONStorage)
final class SpectacleShortcutJSONStorage: NSObject, SpectacleShortcutStorageMigrationDestination {
  private let fileURLProvider: () throws -> URL

  /// `fileURLProvider` is for tests; the app uses the file in Application Support.
  init(fileURLProvider: @escaping () throws -> URL) {
    self.fileURLProvider = fileURLProvider
    super.init()
  }

  override convenience init() {
    self.init(fileURLProvider: SpectacleShortcutJSONStorage.defaultShortcutsFileURL)
  }

  static func defaultShortcutsFileURL() throws -> URL {
    let applicationSupportDirectory = try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    let spectacleDirectory = applicationSupportDirectory.appendingPathComponent("Spectacle")
    try FileManager.default.createDirectory(at: spectacleDirectory, withIntermediateDirectories: true)
    return spectacleDirectory.appendingPathComponent("Shortcuts.json").resolvingSymlinksInPath()
  }

  var isMigrationNeeded: Bool {
    guard let shortcutsFileURL = shortcutsFileURL() else {
      return true
    }
    return !FileManager.default.fileExists(atPath: shortcutsFileURL.path)
  }

  func loadShortcuts(action: SpectacleShortcutAction?) -> [SpectacleShortcut]? {
    guard let shortcutsFileURL = shortcutsFileURL(), let content = try? Data(contentsOf: shortcutsFileURL) else {
      return nil
    }
    let jsonObject: Any
    do {
      jsonObject = try JSONSerialization.jsonObject(with: content)
    } catch {
      NSLog("Deserializing shortcuts failed: %@", error.localizedDescription)
      return nil
    }
    guard let jsonArray = jsonObject as? [[String: Any]] else {
      NSLog("Deserializing shortcuts failed: the file isn't a list of shortcuts")
      return nil
    }
    return jsonArray.compactMap { jsonObject -> SpectacleShortcut? in
      guard let shortcutName = jsonObject["shortcut_name"] as? String else {
        return nil
      }
      return SpectacleShortcut(
        shortcutName: shortcutName,
        shortcutKeyBinding: jsonObject["shortcut_key_binding"] as? String,
        shortcutAction: action)
    }
  }

  func storeShortcuts(_ shortcuts: [SpectacleShortcut]) {
    guard let shortcutsFileURL = shortcutsFileURL() else {
      return
    }
    let jsonArray: [[String: Any]] = shortcuts.map { shortcut in
      let shortcutKeyBinding: String? = shortcut.shortcutKeyBinding
      return [
        "shortcut_name": shortcut.shortcutName ?? "",
        "shortcut_key_binding": shortcutKeyBinding.map { $0 as Any } ?? NSNull(),
      ]
    }
    do {
      let contents = try JSONSerialization.data(withJSONObject: jsonArray, options: .prettyPrinted)
      try contents.write(to: shortcutsFileURL, options: .atomic)
    } catch {
      NSLog("Unable to store shortcuts at %@: %@", shortcutsFileURL.path, error.localizedDescription)
    }
  }

  private func shortcutsFileURL() -> URL? {
    do {
      return try fileURLProvider()
    } catch {
      NSLog("Unable to locate the shortcuts file: %@", error.localizedDescription)
      return nil
    }
  }
}

/// The legacy store: one keyed archive per shortcut in user defaults, keyed by shortcut name. Only
/// read, to migrate shortcuts saved by older versions of Spectacle.
///
/// The archives predate secure coding, so it stays off. Very old versions archived shortcuts under
/// other class names, which are mapped to `SpectacleShortcut` here.
@objc(SpectacleShortcutUserDefaultsStorage)
final class SpectacleShortcutUserDefaultsStorage: NSObject, SpectacleShortcutStorage {
  private static let registerLegacyClassNames: Void = {
    for className in ["SpectacleHotKey", "ZeroKitHotKey", "ZKHotKey"] {
      NSKeyedUnarchiver.setClass(SpectacleShortcut.self, forClassName: className)
    }
  }()

  private let userDefaults: UserDefaults

  init(userDefaults: UserDefaults) {
    _ = Self.registerLegacyClassNames
    self.userDefaults = userDefaults
    super.init()
  }

  override convenience init() {
    self.init(userDefaults: .standard)
  }

  func loadShortcuts(action: SpectacleShortcutAction?) -> [SpectacleShortcut]? {
    SpectacleShortcutNames.all.compactMap { shortcutName in
      userDefaults.data(forKey: shortcutName)
        .flatMap(Self.unarchiveShortcut)
        .flatMap { $0.copy(shortcutAction: action) }
    }
  }

  func storeShortcuts(_ shortcuts: [SpectacleShortcut]) {
    for shortcut in shortcuts {
      guard let shortcutName = shortcut.shortcutName else {
        continue
      }
      let shortcutData = Self.archiveShortcut(shortcut)
      if shortcutData != userDefaults.data(forKey: shortcutName) {
        userDefaults.set(shortcutData, forKey: shortcutName)
      }
    }
  }

  static func archiveShortcut(_ shortcut: SpectacleShortcut) -> Data {
    let archiver = NSKeyedArchiver(requiringSecureCoding: false)
    archiver.encode(shortcut, forKey: NSKeyedArchiveRootObjectKey)
    archiver.finishEncoding()
    return archiver.encodedData
  }

  static func unarchiveShortcut(_ data: Data) -> SpectacleShortcut? {
    do {
      let unarchiver = try NSKeyedUnarchiver(forReadingFrom: data)
      unarchiver.requiresSecureCoding = false
      defer { unarchiver.finishDecoding() }
      return unarchiver.decodeObject(forKey: NSKeyedArchiveRootObjectKey) as? SpectacleShortcut
    } catch {
      NSLog("Spectacle: unable to read a stored shortcut: %@", error.localizedDescription)
      return nil
    }
  }
}

/// The shortcuts Lens starts with, and goes back to on "Restore Defaults".
@objc(SpectacleDefaultShortcuts)
final class SpectacleDefaultShortcuts: NSObject {
  /// A nil key binding means the shortcut starts out unset.
  static let keyBindings: [(name: String, keyBinding: String?)] = [
    ("MoveToCenter", "alt+cmd+c"),
    ("MoveToFullscreen", "alt+cmd+f"),
    ("MoveToLeftHalf", "alt+cmd+left"),
    ("MoveToRightHalf", "alt+cmd+right"),
    ("MoveToTopHalf", "alt+cmd+up"),
    ("MoveToBottomHalf", "alt+cmd+down"),
    ("MoveToUpperLeft", "ctrl+cmd+left"),
    ("MoveToLowerLeft", "ctrl+shift+cmd+left"),
    ("MoveToUpperRight", "ctrl+cmd+right"),
    ("MoveToLowerRight", "ctrl+shift+cmd+right"),
    ("MoveToNextDisplay", "ctrl+alt+cmd+right"),
    ("MoveToPreviousDisplay", "ctrl+alt+cmd+left"),
    ("MoveToNextThird", "ctrl+alt+right"),
    ("MoveToPreviousThird", "ctrl+alt+left"),
    ("MakeLarger", "ctrl+alt+shift+right"),
    ("MakeSmaller", "ctrl+alt+shift+left"),
    ("UndoLastMove", "alt+cmd+z"),
    ("RedoLastMove", "alt+shift+cmd+z"),
    ("MoveToLeftSixty", "ctrl+alt+cmd+6"),
    ("MoveToRightForty", "ctrl+alt+cmd+4"),
    ("MoveToCenterSeventy", "ctrl+alt+cmd+c"),
    ("MoveToReadingColumn", "ctrl+alt+cmd+r"),
    ("MoveToCustom1", nil),
    ("MoveToCustom2", nil),
    ("MoveToCustom3", nil),
    ("ShowLayoutPanel", "ctrl+alt+cmd+space"),
    ("RestoreWorkspace1", "ctrl+alt+cmd+1"),
    ("RestoreWorkspace2", "ctrl+alt+cmd+2"),
    ("RestoreWorkspace3", "ctrl+alt+cmd+3"),
    ("SaveWorkspace1", "ctrl+alt+shift+cmd+1"),
    ("SaveWorkspace2", "ctrl+alt+shift+cmd+2"),
    ("SaveWorkspace3", "ctrl+alt+shift+cmd+3"),
    ("ShowGridOverlay", "ctrl+alt+cmd+g"),
    ("FocusLeft", "ctrl+shift+left"),
    ("FocusRight", "ctrl+shift+right"),
    ("FocusUp", "ctrl+shift+up"),
    ("FocusDown", "ctrl+shift+down"),
  ]

  @objc(shortcutsWithAction:)
  static func shortcuts(action: SpectacleShortcutAction?) -> [SpectacleShortcut] {
    keyBindings.map {
      SpectacleShortcut(shortcutName: $0.name, shortcutKeyBinding: $0.keyBinding, shortcutAction: action)
        as SpectacleShortcut
    }
  }

  /// `stored` plus the default for every shortcut name it doesn't mention, so shortcuts saved by an
  /// older version (or migrated from Spectacle) still get ones added since, such as the display
  /// shortcuts. A name stored as cleared stays cleared. A default whose keys another stored
  /// shortcut already uses is added cleared instead, so it never takes over a key in use.
  static func fillingInMissing(_ stored: [SpectacleShortcut], action: SpectacleShortcutAction?)
    -> [SpectacleShortcut]
  {
    guard !stored.isEmpty else {
      return shortcuts(action: action)
    }
    let storedNames = Set(stored.compactMap(\.shortcutName))
    let usedKeys = stored.filter { !$0.isClearedShortcut() }.map(keys)
    var result = stored
    for shortcut in shortcuts(action: action) where !storedNames.contains(shortcut.shortcutName ?? "") {
      if !shortcut.isClearedShortcut() && usedKeys.contains(where: { $0 == keys(shortcut) }) {
        result.append(SpectacleShortcut(shortcutName: shortcut.shortcutName, shortcutKeyBinding: nil, shortcutAction: action))
      } else {
        result.append(shortcut)
      }
    }
    return result
  }

  private static func keys(_ shortcut: SpectacleShortcut) -> [UInt] {
    [UInt(bitPattern: shortcut.shortcutKeyCode),
     SpectacleShortcutTranslations.convertModifiersToCarbonIfNecessary(shortcut.shortcutModifiers)]
  }
}
