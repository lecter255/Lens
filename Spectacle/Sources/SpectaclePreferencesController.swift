import Cocoa

/// Owns the settings window (built in SwiftUI by `SpectacleSettingsWindowController`) and the
/// shortcut recorders and settings it shows.
@objc(SpectaclePreferencesController)
final class SpectaclePreferencesController: NSWindowController {
  static let shortcutChangedNotification = Notification.Name("SpectacleShortcutChangedNotification")
  static let restoreDefaultShortcutsNotification = Notification.Name("SpectacleRestoreDefaultShortcutsNotification")

  /// The shortcuts that get a recorder, in the order the settings window used to list them.
  static let recordedShortcutNames = [
    "MoveToCenter", "MoveToFullscreen", "MoveToLeftHalf", "MoveToRightHalf", "MoveToTopHalf",
    "MoveToBottomHalf", "MoveToUpperLeft", "MoveToLowerLeft", "MoveToUpperRight", "MoveToLowerRight",
    "MoveToNextDisplay", "MoveToPreviousDisplay", "MoveToNextThird", "MoveToPreviousThird",
    "MakeLarger", "MakeSmaller", "UndoLastMove", "RedoLastMove",
  ]

  private let shortcutManager: SpectacleShortcutManager
  private let windowPositionManager: SpectacleWindowPositionManager
  private let shortcutStorage: SpectacleShortcutStorage
  private let shortcutRecorders: [String: SpectacleShortcutRecorder]
  private var settingsWindowController: SpectacleSettingsWindowController?

  @objc(initWithShortcutManager:windowPositionManager:shortcutStorage:)
  init(
    shortcutManager: SpectacleShortcutManager,
    windowPositionManager: SpectacleWindowPositionManager,
    shortcutStorage: SpectacleShortcutStorage
  ) {
    self.shortcutManager = shortcutManager
    self.windowPositionManager = windowPositionManager
    self.shortcutStorage = shortcutStorage
    var recorders: [String: SpectacleShortcutRecorder] = [:]
    for shortcutName in Self.recordedShortcutNames {
      recorders[shortcutName] = SpectacleShortcutRecorder(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
    }
    shortcutRecorders = recorders
    super.init(window: nil)
    loadRegisteredShortcuts()
    let settingsWindowController = SpectacleSettingsWindowController(dataSource: self)
    self.settingsWindowController = settingsWindowController
    window = settingsWindowController.window
    let notificationCenter = NotificationCenter.default
    for name in [Self.shortcutChangedNotification, Self.restoreDefaultShortcutsNotification] {
      notificationCenter.addObserver(self, selector: #selector(loadRegisteredShortcuts), name: name, object: nil)
    }
  }

  required init?(coder: NSCoder) {
    fatalError("SpectaclePreferencesController is not loaded from a nib")
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  override func showWindow(_ sender: Any?) {
    settingsWindowController?.reload()
    super.showWindow(sender)
  }

  /// Gives each recorder its current shortcut, then refreshes the settings window.
  @objc func loadRegisteredShortcuts() {
    for (shortcutName, recorder) in shortcutRecorders {
      recorder.shortcutName = shortcutName
      recorder.shortcut = shortcutManager.shortcut(forShortcutName: shortcutName)
      recorder.delegate = self
      recorder.shortcutValidation = SpectacleShortcutValidation(
        shortcutManager: shortcutManager, validators: [SpectacleRegisteredShortcutValidator()])
    }
    settingsWindowController?.reload()
  }

  /// The action every shortcut set from the settings window performs: move the frontmost window.
  private func moveFrontmostWindow(_ shortcut: SpectacleShortcut) {
    windowPositionManager.moveFrontmostWindowElement(
      SpectacleAccessibilityElement.frontmostWindowElement(), action: shortcut.windowAction)
  }
}

extension SpectaclePreferencesController: SpectacleShortcutRecorderDelegate {
  func shortcutRecorder(_ shortcutRecorder: SpectacleShortcutRecorder, didReceiveNewShortcut shortcut: SpectacleShortcut) {
    shortcutManager.updateShortcut(shortcut.copy(shortcutAction: { [weak self] in self?.moveFrontmostWindow($0) }))
    NotificationCenter.default.post(name: Self.shortcutChangedNotification, object: self)
  }

  func shortcutRecorder(_ shortcutRecorder: SpectacleShortcutRecorder, didClearExistingShortcut shortcut: SpectacleShortcut) {
    shortcutManager.clearShortcut(shortcut)
    NotificationCenter.default.post(name: Self.shortcutChangedNotification, object: self)
  }
}

extension SpectaclePreferencesController: SpectacleSettingsDataSource {
  func settingsShortcutRecorder(forShortcutName shortcutName: String) -> NSView {
    shortcutRecorders[shortcutName] ?? NSView()
  }

  func settingsShortcutDisplayString(forShortcutName shortcutName: String) -> String? {
    guard let shortcut = shortcutManager.shortcut(forShortcutName: shortcutName), !shortcut.isClearedShortcut() else {
      return nil
    }
    return shortcut.displayString()
  }

  func settingsRestoreDefaultShortcuts() {
    SpectacleUtilities.displayRestoreDefaultsAlert {
      let shortcuts = SpectacleDefaultShortcuts.shortcuts(action: { [weak self] in self?.moveFrontmostWindow($0) })
      shortcutManager.updateShortcuts(shortcuts)
      NotificationCenter.default.post(name: Self.restoreDefaultShortcutsNotification, object: self)
    }
  }

  func settingsIsLoginItemEnabled() -> Bool {
    SpectacleLoginItemHelper.isLoginItemEnabled(for: .main)
  }

  func settingsSetLoginItemEnabled(_ enabled: Bool) {
    if enabled {
      SpectacleLoginItemHelper.enableLoginItem(for: .main)
    } else {
      SpectacleLoginItemHelper.disableLoginItem(for: .main)
    }
  }

  func settingsIsStatusItemEnabled() -> Bool {
    UserDefaults.standard.bool(forKey: "StatusItemEnabled")
  }

  func settingsSetStatusItemEnabled(_ enabled: Bool) {
    let userDefaults = UserDefaults.standard
    guard userDefaults.bool(forKey: "StatusItemEnabled") != enabled else {
      return
    }
    var confirmed = true
    if !enabled && !userDefaults.bool(forKey: "BackgroundAlertSuppressed") {
      // Hiding the icon leaves the app running with no visible way back, so say how to return.
      SpectacleUtilities.displayRunningInBackgroundAlert { isConfirmed, isSuppressed in
        confirmed = isConfirmed
        userDefaults.set(isSuppressed, forKey: "BackgroundAlertSuppressed")
      }
    }
    guard confirmed else {
      return
    }
    userDefaults.set(enabled, forKey: "StatusItemEnabled")
    let notificationName = enabled ? "SpectacleStatusItemEnabledNotification" : "SpectacleStatusItemDisabledNotification"
    NotificationCenter.default.post(name: Notification.Name(notificationName), object: self)
  }
}
