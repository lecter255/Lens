import Cocoa

/// Owns the settings window (built in SwiftUI by `LensSettingsWindowController`) and the
/// shortcut recorders and settings it shows.
@objc(LensPreferencesController)
final class LensPreferencesController: NSWindowController {
  static let shortcutChangedNotification = Notification.Name("LensShortcutChangedNotification")
  static let restoreDefaultShortcutsNotification = Notification.Name("LensRestoreDefaultShortcutsNotification")

  /// The shortcuts that get a recorder, in the order the settings window used to list them.
  static let recordedShortcutNames = LensShortcutNames.all

  private let shortcutManager: LensShortcutManager
  private let windowPositionManager: LensWindowPositionManager
  private let shortcutStorage: LensShortcutStorage
  private let shortcutRecorders: [String: LensShortcutRecorder]
  private var settingsWindowController: LensSettingsWindowController?

  @objc(initWithShortcutManager:windowPositionManager:shortcutStorage:)
  init(
    shortcutManager: LensShortcutManager,
    windowPositionManager: LensWindowPositionManager,
    shortcutStorage: LensShortcutStorage
  ) {
    self.shortcutManager = shortcutManager
    self.windowPositionManager = windowPositionManager
    self.shortcutStorage = shortcutStorage
    var recorders: [String: LensShortcutRecorder] = [:]
    for shortcutName in Self.recordedShortcutNames {
      recorders[shortcutName] = LensShortcutRecorder(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
    }
    shortcutRecorders = recorders
    super.init(window: nil)
    loadRegisteredShortcuts()
    let settingsWindowController = LensSettingsWindowController(dataSource: self)
    self.settingsWindowController = settingsWindowController
    window = settingsWindowController.window
    let notificationCenter = NotificationCenter.default
    for name in [Self.shortcutChangedNotification, Self.restoreDefaultShortcutsNotification] {
      notificationCenter.addObserver(self, selector: #selector(loadRegisteredShortcuts), name: name, object: nil)
    }
  }

  required init?(coder: NSCoder) {
    fatalError("LensPreferencesController is not loaded from a nib")
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  override func showWindow(_ sender: Any?) {
    settingsWindowController?.reload()
    super.showWindow(sender)
  }

  /// Shows the settings window on `tab`.
  func showWindow(tab: SettingsModel.Tab) {
    settingsWindowController?.select(tab)
    showWindow(self)
  }

  /// Gives each recorder its current shortcut, then refreshes the settings window.
  @objc func loadRegisteredShortcuts() {
    for (shortcutName, recorder) in shortcutRecorders {
      recorder.shortcutName = shortcutName
      recorder.shortcut = shortcutManager.shortcut(forShortcutName: shortcutName)
      recorder.delegate = self
      recorder.shortcutValidation = LensShortcutValidation(
        shortcutManager: shortcutManager, validators: [LensRegisteredShortcutValidator()])
    }
    settingsWindowController?.reload()
  }

  /// The action every shortcut set from the settings window performs: move the frontmost window.
  private func moveFrontmostWindow(_ shortcut: LensShortcut) {
    if let handler = LensActionRouter.handler {
      handler(shortcut.windowAction)
      return
    }
    windowPositionManager.moveFrontmostWindowElement(
      LensAccessibilityElement.frontmostWindowElement(), action: shortcut.windowAction)
  }
}

extension LensPreferencesController: LensShortcutRecorderDelegate {
  func shortcutRecorder(_ shortcutRecorder: LensShortcutRecorder, didReceiveNewShortcut shortcut: LensShortcut) {
    shortcutManager.updateShortcut(shortcut.copy(shortcutAction: { [weak self] in self?.moveFrontmostWindow($0) }))
    NotificationCenter.default.post(name: Self.shortcutChangedNotification, object: self)
  }

  func shortcutRecorder(_ shortcutRecorder: LensShortcutRecorder, didClearExistingShortcut shortcut: LensShortcut) {
    shortcutManager.clearShortcut(shortcut)
    NotificationCenter.default.post(name: Self.shortcutChangedNotification, object: self)
  }
}

extension LensPreferencesController: LensSettingsDataSource {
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
    LensUtilities.displayRestoreDefaultsAlert {
      let shortcuts = LensDefaultShortcuts.shortcuts(action: { [weak self] in self?.moveFrontmostWindow($0) })
      shortcutManager.updateShortcuts(shortcuts)
      NotificationCenter.default.post(name: Self.restoreDefaultShortcutsNotification, object: self)
    }
  }

  func settingsIsLoginItemEnabled() -> Bool {
    LensLoginItemHelper.isLoginItemEnabled(for: .main)
  }

  func settingsSetLoginItemEnabled(_ enabled: Bool) {
    if enabled {
      LensLoginItemHelper.enableLoginItem(for: .main)
    } else {
      LensLoginItemHelper.disableLoginItem(for: .main)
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
      LensUtilities.displayRunningInBackgroundAlert { isConfirmed, isSuppressed in
        confirmed = isConfirmed
        userDefaults.set(isSuppressed, forKey: "BackgroundAlertSuppressed")
      }
    }
    guard confirmed else {
      return
    }
    userDefaults.set(enabled, forKey: "StatusItemEnabled")
    let notificationName = enabled ? "LensStatusItemEnabledNotification" : "LensStatusItemDisabledNotification"
    NotificationCenter.default.post(name: Notification.Name(notificationName), object: self)
  }
}
