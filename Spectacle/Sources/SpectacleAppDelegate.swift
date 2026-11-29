import Cocoa

/// The app delegate, created by `Spectacle.xib`: sets up the shortcuts, the status item and its
/// menu, the settings window and the first-run tour, and turns the shortcuts off in apps where
/// they shouldn't fire.
@objc(SpectacleAppDelegate)
final class SpectacleAppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
  static let shortcutChangedNotification = Notification.Name("SpectacleShortcutChangedNotification")

  @IBOutlet var statusItemMenu: NSMenu!
  @IBOutlet var moveToCenterShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToFullscreenShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToLeftShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToRightShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToTopShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToBottomShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToUpperLeftShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToLowerLeftShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToUpperRightShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToLowerRightShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToNextDisplayShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToPreviousDisplayShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToNextThirdShortcutMenuItem: NSMenuItem!
  @IBOutlet var moveToPreviousThirdShortcutMenuItem: NSMenuItem!
  @IBOutlet var makeLargerShortcutMenuItem: NSMenuItem!
  @IBOutlet var makeSmallerShortcutMenuItem: NSMenuItem!
  @IBOutlet var undoLastMoveShortcutMenuItem: NSMenuItem!
  @IBOutlet var redoLastMoveShortcutMenuItem: NSMenuItem!
  @IBOutlet var disableShortcutsForAnHourMenuItem: NSMenuItem!
  @IBOutlet var disableShortcutsForApplicationMenuItem: NSMenuItem!

  private var statusPanel: SpectacleStatusPanel?
  private var onboardingWindowController: SpectacleOnboardingWindowController?
  private var shortcutMenuItems: [String: NSMenuItem] = [:]
  private var statusItem: NSStatusItem?
  private var shortcutStorage: SpectacleShortcutStorage!
  private var shortcutManager: SpectacleShortcutManager!
  private var windowPositionManager: SpectacleWindowPositionManager!
  private var preferencesController: SpectaclePreferencesController!
  private var disableShortcutsForAnHourTimer: Timer?
  private var blacklistedApplications: Set<String> = []
  private var disabledApplications: Set<String> = []
  private var shortcutsAreDisabledForAnHour = false
  private var accessibilityDialog: SpectacleAccessibilityDialog?
  private var displaySettingsMenu: SpectacleDisplaySettingsMenu?

  static var isRunningUnitTests: Bool {
    ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
      || NSClassFromString("XCTestCase") != nil
  }

  // MARK: - Launch

  func applicationDidFinishLaunching(_ notification: Notification) {
    // When the app is acting as the host for unit tests, skip all side effects: registering global
    // hot keys, adding a status item, and (most importantly) presenting the accessibility dialog,
    // which would get in the way of the test run on a CI machine.
    if Self.isRunningUnitTests {
      return
    }
    // A hung app would otherwise block Lens's main thread for the Accessibility API's default of about
    // six seconds on every call. Setting it on the system-wide element applies it to every element.
    AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.5)
    LensActionRouter.handler = { [weak self] action in
      self?.moveFrontmostWindow(action: action)
    }
    let notificationCenter = NotificationCenter.default
    let workspaceNotificationCenter = NSWorkspace.shared.notificationCenter
    let observers: [(Selector, Notification.Name)] = [
      (#selector(enableStatusItem), Notification.Name("SpectacleStatusItemEnabledNotification")),
      (#selector(disableStatusItem), Notification.Name("SpectacleStatusItemDisabledNotification")),
      (#selector(updateShortcutMenuItems), Self.shortcutChangedNotification),
      (#selector(updateShortcutMenuItems), SpectaclePreferencesController.restoreDefaultShortcutsNotification),
      (#selector(menuDidSendAction(_:)), NSMenu.didSendActionNotification),
      (#selector(inputSourceSelectionDidChange), NSTextInputContext.keyboardSelectionDidChangeNotification),
    ]
    for (selector, name) in observers {
      notificationCenter.addObserver(self, selector: selector, name: name, object: nil)
    }
    workspaceNotificationCenter.addObserver(
      self, selector: #selector(applicationDidActivate(_:)),
      name: NSWorkspace.didActivateApplicationNotification, object: nil)
    workspaceNotificationCenter.addObserver(
      self, selector: #selector(applicationDidDeactivate(_:)),
      name: NSWorkspace.didDeactivateApplicationNotification, object: nil)
    SpectacleUtilities.registerDefaults(for: .main)
    SpectacleAppearance.shared.start()
    let menuItems: [String: NSMenuItem?] = [
      "MoveToCenter": moveToCenterShortcutMenuItem,
      "MoveToFullscreen": moveToFullscreenShortcutMenuItem,
      "MoveToLeftHalf": moveToLeftShortcutMenuItem,
      "MoveToRightHalf": moveToRightShortcutMenuItem,
      "MoveToTopHalf": moveToTopShortcutMenuItem,
      "MoveToBottomHalf": moveToBottomShortcutMenuItem,
      "MoveToUpperLeft": moveToUpperLeftShortcutMenuItem,
      "MoveToLowerLeft": moveToLowerLeftShortcutMenuItem,
      "MoveToUpperRight": moveToUpperRightShortcutMenuItem,
      "MoveToLowerRight": moveToLowerRightShortcutMenuItem,
      "MoveToNextDisplay": moveToNextDisplayShortcutMenuItem,
      "MoveToPreviousDisplay": moveToPreviousDisplayShortcutMenuItem,
      "MoveToNextThird": moveToNextThirdShortcutMenuItem,
      "MoveToPreviousThird": moveToPreviousThirdShortcutMenuItem,
      "MakeLarger": makeLargerShortcutMenuItem,
      "MakeSmaller": makeSmallerShortcutMenuItem,
      "UndoLastMove": undoLastMoveShortcutMenuItem,
      "RedoLastMove": redoLastMoveShortcutMenuItem,
    ]
    shortcutMenuItems = menuItems.compactMapValues { $0 }
    let userDefaults = UserDefaults.standard
    // Always disable shortcuts while Spectacle itself is frontmost so the shortcut recorder in the
    // preferences window can capture key combinations that are already registered as hot keys.
    var blacklisted = Set(userDefaults.stringArray(forKey: "BlacklistedApplications") ?? [])
    if let ownBundleIdentifier = Bundle.main.bundleIdentifier {
      blacklisted.insert(ownBundleIdentifier)
    }
    blacklistedApplications = blacklisted
    disabledApplications = Set(userDefaults.stringArray(forKey: "DisabledApplications") ?? [])
    shortcutStorage = SpectacleMigratingShortcutStorage.standard()
    shortcutManager = SpectacleShortcutManager(shortcutStorage: shortcutStorage)
    windowPositionManager = SpectacleWindowPositionManager(
      screenDetector: SpectacleScreenDetector(),
      windowPositionCalculator: SpectacleWindowPositionCalculator(),
      sharedWorkspace: .shared)
    windowPositionManager.showsSnapHUD = true
    addDisplaySettingsMenuItems()
    preferencesController = SpectaclePreferencesController(
      shortcutManager: shortcutManager, windowPositionManager: windowPositionManager, shortcutStorage: shortcutStorage)
    shortcutsAreDisabledForAnHour = false
    manageShortcuts()
    disableShortcutsIfFrontmostApplicationIsBlacklistedOrDisabled()
    if userDefaults.bool(forKey: "StatusItemEnabled") {
      enableStatusItem()
    }
    updateShortcutMenuItems()
    notificationCenter.addObserver(
      self, selector: #selector(showOnboarding),
      name: Notification.Name(SpectacleOnboardingWindowController.showNotificationName), object: nil)
    // The first-run tour asks for Accessibility access itself; after that, the plain dialog does.
    if SpectacleOnboardingWindowController.isCompleted {
      showAccessibilityAccessDialogIfNeeded()
    } else {
      showOnboarding()
    }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    showPreferencesWindow(self)
    return true
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
    NSWorkspace.shared.notificationCenter.removeObserver(self)
  }

  @objc private func showOnboarding() {
    let controller = onboardingWindowController ?? SpectacleOnboardingWindowController()
    if onboardingWindowController == nil {
      controller.delegate = self
      onboardingWindowController = controller
    }
    controller.show()
  }

  /// Registers the stored shortcuts, or the defaults when none are stored.
  private func manageShortcuts() {
    let action: SpectacleShortcutAction = { [weak self] shortcut in
      guard let self = self else {
        return
      }
      self.moveFrontmostWindow(action: shortcut.windowAction)
      // Lets the first-run tour see the shortcut even when the hot key took the key press first.
      NotificationCenter.default.post(
        name: Notification.Name(SpectacleOnboardingWindowController.shortcutPerformedNotificationName),
        object: self,
        userInfo: [SpectacleOnboardingWindowController.shortcutNameUserInfoKey: shortcut.shortcutName ?? ""])
    }
    let shortcuts = shortcutStorage.loadShortcuts(action: action) ?? []
    shortcutManager.manageShortcuts(SpectacleDefaultShortcuts.fillingInMissing(shortcuts, action: action))
  }

  /// Runs a shortcut's action: a Lens command, or a layout for the frontmost window.
  private func moveFrontmostWindow(action: String) {
    if action.hasPrefix(LensCommand.prefix) {
      if let command = LensCommand(rawValue: action) {
        perform(command)
      }
      return
    }
    windowPositionManager.moveFrontmostWindowElement(SpectacleAccessibilityElement.frontmostWindowElement(), action: action)
  }

  private func perform(_ command: LensCommand) {
    if let slot = command.workspaceSlot {
      performWorkspace(slot: slot, save: command.isSaveWorkspace)
      return
    }
    if let direction = command.focusDirection {
      LensFocus.focus(direction)
      return
    }
    switch command {
    case .showLayoutPanel:
      if let button = statusItem?.button, let statusPanel = statusPanel {
        statusPanel.toggle(relativeTo: button)
      } else {
        let panel = statusPanel ?? SpectacleStatusPanel()
        panel.delegate = self
        statusPanel = panel
        panel.toggleWithoutButton()
      }
    case .showGridOverlay:
      let style = KeyboardStyle.current
      var shortcuts: [String: String] = [:]
      for shortcut in shortcutManager.shortcuts() where !shortcut.isClearedShortcut() {
        if let name = shortcut.shortcutName {
          shortcuts[name] = style.format(shortcut.displayString())
        }
      }
      let overlay = LensGridOverlay.shared
      if overlay.didMoveWindow == nil {
        overlay.didMoveWindow = { [weak self] window, oldRect, newRect in
          self?.windowPositionManager.recordMove(of: window, from: oldRect, to: newRect)
        }
      }
      overlay.toggle(shortcuts: shortcuts)
    default:
      break
    }
  }

  /// Saves or restores a workspace and says what happened in the snap HUD.
  func performWorkspace(slot: Int, save: Bool) {
    let workspaces = LensWorkspaces.shared
    let name = workspaces.name(slot: slot)
    if save {
      let count = workspaces.save(slot: slot)?.windows.count ?? 0
      SpectacleSnapHUD.shared.showMessage(
        "\(name) saved", detail: count == 1 ? "1 window" : "\(count) windows")
      return
    }
    guard let moved = workspaces.restore(slot: slot) else {
      NSSound.beep()
      SpectacleSnapHUD.shared.showMessage("\(name) is empty", detail: "Save it first from the panel or Settings")
      return
    }
    SpectacleSnapHUD.shared.showMessage(
      "\(name) restored", detail: moved == 1 ? "1 window moved" : "\(moved) windows moved")
  }

  private func moveFrontmostWindow(_ action: WindowAction) {
    moveFrontmostWindow(action: action.rawValue)
  }

  // MARK: - Menu actions

  @IBAction func showPreferencesWindow(_ sender: Any?) {
    preferencesController.showWindow(sender)
  }

  @IBAction func moveFrontmostWindowToFullscreen(_ sender: Any?) { moveFrontmostWindow(.fullscreen) }
  @IBAction func moveFrontmostWindowToCenter(_ sender: Any?) { moveFrontmostWindow(.center) }
  @IBAction func moveFrontmostWindowToLeftHalf(_ sender: Any?) { moveFrontmostWindow(.leftHalf) }
  @IBAction func moveFrontmostWindowToRightHalf(_ sender: Any?) { moveFrontmostWindow(.rightHalf) }
  @IBAction func moveFrontmostWindowToTopHalf(_ sender: Any?) { moveFrontmostWindow(.topHalf) }
  @IBAction func moveFrontmostWindowToBottomHalf(_ sender: Any?) { moveFrontmostWindow(.bottomHalf) }
  @IBAction func moveFrontmostWindowToUpperLeft(_ sender: Any?) { moveFrontmostWindow(.upperLeft) }
  @IBAction func moveFrontmostWindowToLowerLeft(_ sender: Any?) { moveFrontmostWindow(.lowerLeft) }
  @IBAction func moveFrontmostWindowToUpperRight(_ sender: Any?) { moveFrontmostWindow(.upperRight) }
  @IBAction func moveFrontmostWindowToLowerRight(_ sender: Any?) { moveFrontmostWindow(.lowerRight) }
  @IBAction func moveFrontmostWindowToNextDisplay(_ sender: Any?) { moveFrontmostWindow(.nextDisplay) }
  @IBAction func moveFrontmostWindowToPreviousDisplay(_ sender: Any?) { moveFrontmostWindow(.previousDisplay) }
  @IBAction func moveFrontmostWindowToNextThird(_ sender: Any?) { moveFrontmostWindow(.nextThird) }
  @IBAction func moveFrontmostWindowToPreviousThird(_ sender: Any?) { moveFrontmostWindow(.previousThird) }
  @IBAction func makeFrontmostWindowLarger(_ sender: Any?) { moveFrontmostWindow(.larger) }
  @IBAction func makeFrontmostWindowSmaller(_ sender: Any?) { moveFrontmostWindow(.smaller) }

  @IBAction func undoLastWindowAction(_ sender: Any?) {
    windowPositionManager.undoLastWindowAction()
  }

  @IBAction func redoLastWindowAction(_ sender: Any?) {
    windowPositionManager.redoLastWindowAction()
  }

  @IBAction func disableOrEnableShortcutsForAnHour(_ sender: Any?) {
    if shortcutsAreDisabledForAnHour {
      shortcutsAreDisabledForAnHour = false
      disableShortcutsForAnHourTimer?.invalidate()
      disableShortcutsForAnHourTimer = nil
      enableShortcutsIfPermitted()
      disableShortcutsForAnHourMenuItem.state = .off
    } else {
      shortcutsAreDisabledForAnHour = true
      disableShortcutsForAnHourTimer = Timer.scheduledTimer(
        timeInterval: 3600, target: self, selector: #selector(disableOrEnableShortcutsForAnHour(_:)),
        userInfo: nil, repeats: false)
      shortcutManager.unregisterShortcuts()
      disableShortcutsForAnHourMenuItem.state = .on
    }
  }

  @IBAction func disableOrEnableShortcutsForApplication(_ sender: Any?) {
    // Some processes (such as bare executables or certain Java apps) have no bundle identifier.
    guard let bundleIdentifier = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else {
      NSSound.beep()
      return
    }
    if disabledApplications.contains(bundleIdentifier) {
      disabledApplications.remove(bundleIdentifier)
      enableShortcutsIfPermitted()
      disableShortcutsForApplicationMenuItem.state = .off
    } else {
      disabledApplications.insert(bundleIdentifier)
      shortcutManager.unregisterShortcuts()
      disableShortcutsForApplicationMenuItem.state = .on
    }
    UserDefaults.standard.set(Array(disabledApplications), forKey: "DisabledApplications")
  }

  @IBAction func openSystemPreferences(_ sender: Any?) {
    // This URL opens Privacy & Security > Accessibility in both System Preferences (macOS 12 and
    // earlier) and System Settings (macOS 13+). The dialog stays open as a reminder and closes
    // itself once access is granted.
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
      NSWorkspace.shared.open(url)
    }
  }

  // MARK: - Accessibility access

  private func showAccessibilityAccessDialogIfNeeded() {
    if SpectacleAccessibilityPermission.isGranted {
      return
    }
    // An ordinary window, not an app-modal one, so the menu bar item and settings keep working;
    // it closes itself as soon as access is granted.
    let dialog = accessibilityDialog ?? SpectacleAccessibilityDialog()
    dialog.openSettings = { [weak self] in self?.openSystemPreferences(nil) }
    accessibilityDialog = dialog
    dialog.showIfNeeded()
  }

  // MARK: - Status item

  /// Adds the Appearance submenu and the "Show Snap HUD" toggle just above Preferences.
  private func addDisplaySettingsMenuItems() {
    let menu = SpectacleDisplaySettingsMenu()
    displaySettingsMenu = menu
    var index = statusItemMenu.items.firstIndex { $0.action == #selector(showPreferencesWindow(_:)) }
      ?? statusItemMenu.numberOfItems
    for menuItem in menu.menuItems {
      statusItemMenu.insertItem(menuItem, at: index)
      index += 1
    }
    statusItemMenu.insertItem(.separator(), at: index)
  }

  @objc private func enableStatusItem() {
    if statusItem != nil {
      return
    }
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let statusImage = Bundle.main.image(forResource: "Spectacle Status Item")
    statusImage?.isTemplate = true
    item.button?.image = statusImage
    item.button?.toolTip = "Lens " + SpectacleUtilities.applicationVersion
    // Any click opens the layout panel, which holds everything the old status menu did.
    item.button?.target = self
    item.button?.action = #selector(statusItemClicked(_:))
    item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    statusItem = item
    if statusPanel == nil {
      let panel = SpectacleStatusPanel()
      panel.delegate = self
      statusPanel = panel
    }
  }

  @objc private func disableStatusItem() {
    guard let item = statusItem else {
      return
    }
    statusPanel?.close()
    NSStatusBar.system.removeStatusItem(item)
    statusItem = nil
  }

  @objc private func statusItemClicked(_ sender: Any?) {
    if let button = statusItem?.button {
      statusPanel?.toggle(relativeTo: button)
    }
  }

  // MARK: - Shortcuts

  /// Shows each shortcut's keys next to its item in the status menu.
  @objc private func updateShortcutMenuItems() {
    for (shortcutName, menuItem) in shortcutMenuItems {
      if let shortcut = shortcutManager.shortcut(forShortcutName: shortcutName) {
        menuItem.keyEquivalent = SpectacleShortcutTranslations.translateKeyCode(shortcut.shortcutKeyCode).lowercased()
        menuItem.keyEquivalentModifierMask = NSEvent.ModifierFlags(
          rawValue: SpectacleShortcutTranslations.convertModifiersToCocoaIfNecessary(shortcut.shortcutModifiers))
      } else {
        menuItem.keyEquivalent = ""
        menuItem.keyEquivalentModifierMask = []
      }
    }
  }

  private func shortcutsAreOff(in bundleIdentifier: String?) -> Bool {
    guard let bundleIdentifier = bundleIdentifier else {
      return false
    }
    return blacklistedApplications.contains(bundleIdentifier) || disabledApplications.contains(bundleIdentifier)
  }

  private func enableShortcutsIfPermitted() {
    // Keep them off while they are disabled for an hour, or in a blacklisted or disabled app.
    if shortcutsAreDisabledForAnHour || shortcutsAreOff(in: NSWorkspace.shared.frontmostApplication?.bundleIdentifier) {
      return
    }
    shortcutManager.registerShortcuts()
    NotificationCenter.default.post(name: Self.shortcutChangedNotification, object: self)
  }

  private func disableShortcutsIfFrontmostApplicationIsBlacklistedOrDisabled() {
    if shortcutsAreOff(in: NSWorkspace.shared.frontmostApplication?.bundleIdentifier) {
      shortcutManager.unregisterShortcuts()
    }
  }

  @objc private func applicationDidActivate(_ notification: Notification) {
    let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    if shortcutsAreOff(in: application?.bundleIdentifier) {
      shortcutManager.unregisterShortcuts()
    }
  }

  @objc private func applicationDidDeactivate(_ notification: Notification) {
    let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    if shortcutsAreOff(in: application?.bundleIdentifier) {
      enableShortcutsIfPermitted()
    }
  }

  @objc private func menuDidSendAction(_ notification: Notification) {
    let menuItem = notification.userInfo?["MenuItem"] as? NSMenuItem
    if menuItem?.tag == -1 {
      NSApp.activate(ignoringOtherApps: true)
    }
  }

  @objc private func inputSourceSelectionDidChange() {
    preferencesController.loadRegisteredShortcuts()
    updateShortcutMenuItems()
  }

  // MARK: - NSMenuDelegate

  func menuWillOpen(_ menu: NSMenu) {
    displaySettingsMenu?.refresh()
    let frontmostApplication = NSWorkspace.shared.frontmostApplication
    let bundleIdentifier = frontmostApplication?.bundleIdentifier
    let menuItem = disableShortcutsForApplicationMenuItem!
    menuItem.isHidden = bundleIdentifier.map { blacklistedApplications.contains($0) } ?? false
    if !menuItem.isHidden {
      let format = NSLocalizedString(
        "MenuItemTitleDisableShortcutsForApplication",
        comment: "The menu item title that displays the application to disable shortcuts for")
      menuItem.title = String(format: format, frontmostApplication?.localizedName ?? "")
    }
    menuItem.state = bundleIdentifier.map { disabledApplications.contains($0) } == true ? .on : .off
  }
}

// MARK: - SpectacleOnboardingDelegate

extension SpectacleAppDelegate: SpectacleOnboardingDelegate {
  func onboardingShortcutDisplayString(forShortcutName shortcutName: String) -> String? {
    guard let shortcut = shortcutManager.shortcut(forShortcutName: shortcutName), !shortcut.isClearedShortcut() else {
      return nil
    }
    return shortcut.displayString()
  }

  func onboardingShortcutName(matching event: NSEvent) -> String? {
    let relevantModifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift]
    let eventModifiers = event.modifierFlags.intersection(relevantModifiers)
    for shortcut in shortcutManager.shortcuts() {
      if shortcut.isClearedShortcut() || shortcut.shortcutKeyCode != Int(event.keyCode) {
        continue
      }
      let shortcutModifiers = NSEvent.ModifierFlags(
        rawValue: SpectacleShortcutTranslations.convertModifiersToCocoaIfNecessary(shortcut.shortcutModifiers))
        .intersection(relevantModifiers)
      if shortcutModifiers == eventModifiers {
        return shortcut.shortcutName
      }
    }
    return nil
  }

  func onboardingPerformShortcut(named shortcutName: String) {
    guard let shortcut = shortcutManager.shortcut(forShortcutName: shortcutName) else {
      return
    }
    moveFrontmostWindow(action: shortcut.windowAction)
  }

  func onboardingOpenAccessibilitySettings() {
    openSystemPreferences(self)
  }

  func onboardingShowSettings() {
    NSApp.activate(ignoringOtherApps: true)
    showPreferencesWindow(self)
  }
}

// MARK: - SpectacleStatusPanelDelegate

extension SpectacleAppDelegate: SpectacleStatusPanelDelegate {
  func statusPanelPerformAction(_ actionName: String) {
    moveFrontmostWindow(action: actionName)
  }

  func statusPanelPerformAction(_ actionName: String, fractionNumerator: Double, fractionDenominator: Double) {
    windowPositionManager.moveFrontmostWindowElement(
      SpectacleAccessibilityElement.frontmostWindowElement(), action: actionName,
      fractionNumerator: fractionNumerator, fractionDenominator: fractionDenominator)
  }

  func statusPanelUndo() {
    windowPositionManager.undoLastWindowAction()
  }

  func statusPanelShowPreferences() {
    NSApp.activate(ignoringOtherApps: true)
    showPreferencesWindow(self)
  }

  func statusPanelRedo() {
    windowPositionManager.redoLastWindowAction()
  }

  func statusPanelShowPauseMenu(at point: CGPoint) {
    let menu = NSMenu(title: "Pause")
    let hourItem = NSMenuItem(
      title: disableShortcutsForAnHourMenuItem.title,
      action: #selector(disableOrEnableShortcutsForAnHour(_:)), keyEquivalent: "")
    hourItem.target = self
    hourItem.state = shortcutsAreDisabledForAnHour ? .on : .off
    menu.addItem(hourItem)
    // The same title and check mark the status menu works out for the frontmost app.
    menuWillOpen(statusItemMenu)
    if !disableShortcutsForApplicationMenuItem.isHidden {
      let appItem = NSMenuItem(
        title: disableShortcutsForApplicationMenuItem.title,
        action: #selector(disableOrEnableShortcutsForApplication(_:)), keyEquivalent: "")
      appItem.target = self
      appItem.state = disableShortcutsForApplicationMenuItem.state
      menu.addItem(appItem)
    }
    menu.popUp(positioning: nil, at: point, in: nil)
  }

  func statusPanelShortcutsArePaused() -> Bool {
    shortcutsAreDisabledForAnHour
      || shortcutsAreOff(in: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
  }

  func statusPanelFrontmostWindowRect() -> CGRect {
    guard let element = SpectacleAccessibilityElement.frontmostWindowElement(), !element.isSheet(),
      !element.isSystemDialog()
    else {
      return .null
    }
    return element.rectOfElement()
  }

  func statusPanelShortcutDisplayStrings() -> [String: String] {
    var displayStrings: [String: String] = [:]
    for shortcut in shortcutManager.shortcuts() where !shortcut.isClearedShortcut() {
      displayStrings[shortcut.windowAction] = shortcut.displayString()
    }
    return displayStrings
  }
}
