import Foundation

/// Loads and saves the user's shortcuts. Loading attaches `action` to each shortcut, to run when
/// its keys are pressed.
@objc(LensShortcutStorage)
protocol LensShortcutStorage: NSObjectProtocol {
  /// The stored shortcuts, or nil (or an empty list) if none are stored.
  @objc(loadShortcutsWithAction:)
  func loadShortcuts(action: LensShortcutAction?) -> [LensShortcut]?

  @objc(storeShortcuts:)
  func storeShortcuts(_ shortcuts: [LensShortcut])
}

/// A storage that can take over from an older one, once it holds shortcuts of its own.
protocol LensShortcutStorageMigrationDestination: LensShortcutStorage {
  var isMigrationNeeded: Bool { get }
}

/// The shortcut names Lens knows, in the order the settings window lists them.
enum LensShortcutNames {
  static let all = [
    "MoveToCenter",
    "MoveToFullscreen",
    "MoveToLeftHalf",
    "MoveToRightHalf",
    "MoveToTopHalf",
    "MoveToBottomHalf",
    "MoveToCenterTop",
    "MoveToCenterBottom",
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
@objc(LensMigratingShortcutStorage)
final class LensMigratingShortcutStorage: NSObject, LensShortcutStorage {
  private let shortcutStorage: LensShortcutStorage
  private let migrationDestination: LensShortcutStorageMigrationDestination

  init(shortcutStorage: LensShortcutStorage, migrationDestination: LensShortcutStorageMigrationDestination) {
    self.shortcutStorage = shortcutStorage
    self.migrationDestination = migrationDestination
    super.init()
  }

  /// The app's storage: shortcuts in `Shortcuts.json`, migrated from user defaults on first launch.
  @objc static func standard() -> LensMigratingShortcutStorage {
    LensMigratingShortcutStorage(
      shortcutStorage: LensShortcutUserDefaultsStorage(),
      migrationDestination: LensShortcutJSONStorage())
  }

  func loadShortcuts(action: LensShortcutAction?) -> [LensShortcut]? {
    migrationDestination.isMigrationNeeded
      ? shortcutStorage.loadShortcuts(action: action)
      : migrationDestination.loadShortcuts(action: action)
  }

  func storeShortcuts(_ shortcuts: [LensShortcut]) {
    migrationDestination.storeShortcuts(shortcuts)
  }
}

/// Shortcuts in `~/Library/Application Support/Lens/Shortcuts.json`, as a list of
/// `{"shortcut_name": …, "shortcut_key_binding": …}` objects. A cleared shortcut has a null key
/// binding.
@objc(LensShortcutJSONStorage)
final class LensShortcutJSONStorage: NSObject, LensShortcutStorageMigrationDestination {
  private let fileURLProvider: () throws -> URL

  /// `fileURLProvider` is for tests; the app uses the file in Application Support.
  init(fileURLProvider: @escaping () throws -> URL) {
    self.fileURLProvider = fileURLProvider
    super.init()
  }

  override convenience init() {
    self.init(fileURLProvider: LensShortcutJSONStorage.defaultShortcutsFileURL)
  }

  static func defaultShortcutsFileURL() throws -> URL {
    let lensDirectory = try LensSettingsFolder.url()
    try FileManager.default.createDirectory(at: lensDirectory, withIntermediateDirectories: true)
    return lensDirectory.appendingPathComponent("Shortcuts.json").resolvingSymlinksInPath()
  }

  var isMigrationNeeded: Bool {
    guard let shortcutsFileURL = shortcutsFileURL() else {
      return true
    }
    return !FileManager.default.fileExists(atPath: shortcutsFileURL.path)
  }

  func loadShortcuts(action: LensShortcutAction?) -> [LensShortcut]? {
    guard let shortcutsFileURL = shortcutsFileURL(), let content = try? Data(contentsOf: shortcutsFileURL) else {
      return nil
    }
    let jsonObject: Any
    do {
      jsonObject = try JSONSerialization.jsonObject(with: content)
    } catch {
      NSLog("Deserializing shortcuts failed: %@", error.localizedDescription)
      LensSettingsFolder.keepCopyOfUnreadableFile(at: shortcutsFileURL)
      return nil
    }
    guard let jsonArray = jsonObject as? [[String: Any]] else {
      NSLog("Deserializing shortcuts failed: the file isn't a list of shortcuts")
      LensSettingsFolder.keepCopyOfUnreadableFile(at: shortcutsFileURL)
      return nil
    }
    return jsonArray.compactMap { jsonObject -> LensShortcut? in
      guard let shortcutName = jsonObject["shortcut_name"] as? String else {
        return nil
      }
      return LensShortcut(
        shortcutName: shortcutName,
        shortcutKeyBinding: jsonObject["shortcut_key_binding"] as? String,
        shortcutAction: action)
    }
  }

  func storeShortcuts(_ shortcuts: [LensShortcut]) {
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
/// read, to migrate shortcuts saved in user defaults by early builds.
///
/// The archives predate secure coding, so it stays off. Very old versions archived shortcuts under
/// other class names, which are mapped to `LensShortcut` here.
@objc(LensShortcutUserDefaultsStorage)
final class LensShortcutUserDefaultsStorage: NSObject, LensShortcutStorage {
  private static let registerLegacyClassNames: Void = {
    for className in ["SpectacleShortcut", "SpectacleHotKey", "ZeroKitHotKey", "ZKHotKey"] {
      NSKeyedUnarchiver.setClass(LensShortcut.self, forClassName: className)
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

  func loadShortcuts(action: LensShortcutAction?) -> [LensShortcut]? {
    LensShortcutNames.all.compactMap { shortcutName in
      userDefaults.data(forKey: shortcutName)
        .flatMap(Self.unarchiveShortcut)
        .flatMap { $0.copy(shortcutAction: action) }
    }
  }

  func storeShortcuts(_ shortcuts: [LensShortcut]) {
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

  static func archiveShortcut(_ shortcut: LensShortcut) -> Data {
    let archiver = NSKeyedArchiver(requiringSecureCoding: false)
    archiver.encode(shortcut, forKey: NSKeyedArchiveRootObjectKey)
    archiver.finishEncoding()
    return archiver.encodedData
  }

  static func unarchiveShortcut(_ data: Data) -> LensShortcut? {
    do {
      let unarchiver = try NSKeyedUnarchiver(forReadingFrom: data)
      unarchiver.requiresSecureCoding = false
      defer { unarchiver.finishDecoding() }
      return unarchiver.decodeObject(forKey: NSKeyedArchiveRootObjectKey) as? LensShortcut
    } catch {
      NSLog("Lens: unable to read a stored shortcut: %@", error.localizedDescription)
      return nil
    }
  }
}

/// The shortcuts Lens starts with, and goes back to on "Restore Defaults".
@objc(LensDefaultShortcuts)
final class LensDefaultShortcuts: NSObject {
  /// A nil key binding means the shortcut starts out unset.
  static let keyBindings: [(name: String, keyBinding: String?)] = [
    ("MoveToCenter", "alt+cmd+c"),
    ("MoveToFullscreen", "alt+cmd+f"),
    ("MoveToLeftHalf", "alt+cmd+left"),
    ("MoveToRightHalf", "alt+cmd+right"),
    ("MoveToTopHalf", "alt+cmd+up"),
    ("MoveToBottomHalf", "alt+cmd+down"),
    ("MoveToCenterTop", "ctrl+cmd+up"),
    ("MoveToCenterBottom", "ctrl+cmd+down"),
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
  static func shortcuts(action: LensShortcutAction?) -> [LensShortcut] {
    keyBindings.map {
      LensShortcut(shortcutName: $0.name, shortcutKeyBinding: $0.keyBinding, shortcutAction: action)
        as LensShortcut
    }
  }

  /// Defaults that earlier versions shipped and later changed: shortcut name, old keys.
  static let retiredKeyBindings: [(name: String, keyBinding: String)] = [
    // 0.5.0 put Center Top and Center Bottom on three modifiers; 0.5.1 moved them to Ctrl+Cmd.
    ("MoveToCenterTop", "ctrl+alt+cmd+up"),
    ("MoveToCenterBottom", "ctrl+alt+cmd+down"),
  ]

  /// `stored` with every shortcut still on a retired default moved to the current default, unless
  /// another stored shortcut already uses the current default's keys. Shortcuts people changed
  /// themselves are left alone.
  static func replacingRetiredDefaults(_ stored: [LensShortcut], action: LensShortcutAction?) -> [LensShortcut] {
    let current = Dictionary(keyBindings.map { ($0.name, $0.keyBinding) }, uniquingKeysWith: { first, _ in first })
    var result = stored
    for retired in retiredKeyBindings {
      guard let index = result.firstIndex(where: { $0.shortcutName == retired.name }),
        let newBinding = current[retired.name] ?? nil
      else {
        continue
      }
      let old = LensShortcut(shortcutName: retired.name, shortcutKeyBinding: retired.keyBinding, shortcutAction: nil)
      guard !result[index].isClearedShortcut(), keys(result[index]) == keys(old) else {
        continue
      }
      let replacement = LensShortcut(shortcutName: retired.name, shortcutKeyBinding: newBinding, shortcutAction: action)
      let taken = result.enumerated().contains { offset, shortcut in
        offset != index && !shortcut.isClearedShortcut() && keys(shortcut) == keys(replacement)
      }
      if !taken {
        result[index] = replacement
      }
    }
    return result
  }

  /// `stored` plus the default for every shortcut name it doesn't mention, so shortcuts saved by an
  /// older version still get ones added since, such as the display
  /// shortcuts. A name stored as cleared stays cleared. A default whose keys another stored
  /// shortcut already uses is added cleared instead, so it never takes over a key in use.
  static func fillingInMissing(_ stored: [LensShortcut], action: LensShortcutAction?)
    -> [LensShortcut]
  {
    guard !stored.isEmpty else {
      return shortcuts(action: action)
    }
    let storedNames = Set(stored.compactMap(\.shortcutName))
    let usedKeys = stored.filter { !$0.isClearedShortcut() }.map(keys)
    var result = stored
    for shortcut in shortcuts(action: action) where !storedNames.contains(shortcut.shortcutName ?? "") {
      if !shortcut.isClearedShortcut() && usedKeys.contains(where: { $0 == keys(shortcut) }) {
        result.append(LensShortcut(shortcutName: shortcut.shortcutName, shortcutKeyBinding: nil, shortcutAction: action))
      } else {
        result.append(shortcut)
      }
    }
    return result
  }

  private static func keys(_ shortcut: LensShortcut) -> [UInt] {
    [UInt(bitPattern: shortcut.shortcutKeyCode),
     LensShortcutTranslations.convertModifiersToCarbonIfNecessary(shortcut.shortcutModifiers)]
  }
}

/// Where Lens keeps its files: `~/Library/Application Support/Lens/`.
///
/// Versions up to 0.2.0 kept them in a folder named `Spectacle`, shared with the original app, and
/// used user defaults keys that started with `Spectacle`. `migrate` copies those over once, so an
/// update keeps people's shortcuts, workspaces and settings. Lens never writes to the old folder.
enum LensSettingsFolder {
  static let folderName = "Lens"
  static let legacyFolderName = "Spectacle"
  static let fileNames = ["Shortcuts.json", "Workspaces.json"]
  /// Set once `migrate` has run, so deleting a file later doesn't bring the old one back.
  static let migratedDefaultsKey = "LensSettingsFolderMigrated"
  /// Old user defaults keys and the keys that replace them.
  static let renamedDefaultsKeys: [(old: String, new: String)] = [
    ("SpectacleAppearance", AppearancePreference.defaultsKey),
    ("SpectacleResizeSizes", ResizeSizePreference.defaultsKey),
    ("SpectacleSnapHUDEnabled", LensSnapHUD.enabledDefaultsKey),
    ("SpectacleOnboardingCompleted", LensOnboardingWindowController.completedDefaultsKey),
  ]

  /// The folder in the user's Application Support folder.
  static func url() throws -> URL {
    try applicationSupportDirectory().appendingPathComponent(folderName, isDirectory: true)
  }

  private static func applicationSupportDirectory() throws -> URL {
    try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
  }

  /// Copies a settings file Lens can't read, such as one with a typo from editing it by hand, to
  /// `<name>.unreadable.json` beside it. Lens carries on with its defaults and the next save
  /// replaces the file, so without the copy everything in it would be lost.
  static func keepCopyOfUnreadableFile(at fileURL: URL, fileManager: FileManager = .default) {
    let copyURL = fileURL.deletingPathExtension().appendingPathExtension("unreadable.json")
    do {
      if fileManager.fileExists(atPath: copyURL.path) {
        try fileManager.removeItem(at: copyURL)
      }
      try fileManager.copyItem(at: fileURL, to: copyURL)
      NSLog("Lens: %@ can't be read; kept a copy at %@", fileURL.path, copyURL.path)
    } catch {
      NSLog("Lens: unable to keep a copy of %@: %@", fileURL.path, error.localizedDescription)
    }
  }

  /// Copies files and settings saved by older versions, once. Run at launch, before anything reads
  /// them. Files already in the Lens folder and keys already set are left alone.
  static func migrate(userDefaults: UserDefaults = .standard) {
    guard let applicationSupport = try? applicationSupportDirectory() else {
      return
    }
    migrate(applicationSupport: applicationSupport, userDefaults: userDefaults)
  }

  static func migrate(applicationSupport: URL, userDefaults: UserDefaults, fileManager: FileManager = .default) {
    guard !userDefaults.bool(forKey: migratedDefaultsKey) else {
      return
    }
    let legacyFolder = applicationSupport.appendingPathComponent(legacyFolderName, isDirectory: true)
    let folder = applicationSupport.appendingPathComponent(folderName, isDirectory: true)
    for fileName in fileNames {
      let source = legacyFolder.appendingPathComponent(fileName)
      let destination = folder.appendingPathComponent(fileName)
      guard fileManager.fileExists(atPath: source.path), !fileManager.fileExists(atPath: destination.path) else {
        continue
      }
      do {
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        try fileManager.copyItem(at: source.resolvingSymlinksInPath(), to: destination)
      } catch {
        NSLog("Lens: unable to copy %@ from the old settings folder: %@", fileName, error.localizedDescription)
      }
    }
    for key in renamedDefaultsKeys {
      guard let value = userDefaults.object(forKey: key.old) else {
        continue
      }
      if userDefaults.object(forKey: key.new) == nil {
        userDefaults.set(value, forKey: key.new)
      }
      userDefaults.removeObject(forKey: key.old)
    }
    userDefaults.set(true, forKey: migratedDefaultsKey)
  }
}
