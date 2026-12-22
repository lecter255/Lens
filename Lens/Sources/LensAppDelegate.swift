import Cocoa

/// The app delegate, created by `Lens.xib`: sets up the shortcuts, the status item and its
/// menu, the settings window and the first-run tour, and turns the shortcuts off in apps where
/// they shouldn't fire.
@objc(LensAppDelegate)
final class LensAppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
  static let shortcutChangedNotification = Notification.Name("LensShortcutChangedNotification")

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

  private var statusPanel: LensStatusPanel?
  private var onboardingWindowController: LensOnboardingWindowController?
  private var shortcutMenuItems: [String: NSMenuItem] = [:]
  private var statusItem: NSStatusItem?
  private var shortcutStorage: LensShortcutStorage!
  private var shortcutManager: LensShortcutManager!
  private var windowPositionManager: LensWindowPositionManager!
  private var preferencesController: LensPreferencesController!
  private var blacklistedApplications: Set<String> = []
  private var accessibilityDialog: LensAccessibilityDialog?
  private var displaySettingsMenu: LensDisplaySettingsMenu?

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
      (#selector(enableStatusItem), Notification.Name("LensStatusItemEnabledNotification")),
      (#selector(disableStatusItem), Notification.Name("LensStatusItemDisabledNotification")),
      (#selector(updateShortcutMenuItems), Self.shortcutChangedNotification),
      (#selector(updateShortcutMenuItems), LensPreferencesController.restoreDefaultShortcutsNotification),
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
    LensSettingsFolder.migrate()
    LensUtilities.registerDefaults(for: .main)
    LensAppearance.shared.start()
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
    // Always disable shortcuts while Lens itself is frontmost so the shortcut recorder in the
    // preferences window can capture key combinations that are already registered as hot keys.
    var blacklisted = Set(userDefaults.stringArray(forKey: "BlacklistedApplications") ?? [])
    if let ownBundleIdentifier = Bundle.main.bundleIdentifier {
      blacklisted.insert(ownBundleIdentifier)
    }
    blacklistedApplications = blacklisted
    shortcutStorage = LensMigratingShortcutStorage.standard()
    shortcutManager = LensShortcutManager(shortcutStorage: shortcutStorage)
    windowPositionManager = LensWindowPositionManager(
      screenDetector: LensScreenDetector(),
      windowPositionCalculator: LensWindowPositionCalculator(),
      sharedWorkspace: .shared)
    windowPositionManager.showsSnapHUD = true
    addDisplaySettingsMenuItems()
    preferencesController = LensPreferencesController(
      shortcutManager: shortcutManager, windowPositionManager: windowPositionManager, shortcutStorage: shortcutStorage)
    manageShortcuts()
    disableShortcutsIfFrontmostApplicationIsBlacklisted()
    if userDefaults.bool(forKey: "StatusItemEnabled") {
      enableStatusItem()
    }
    updateShortcutMenuItems()
    notificationCenter.addObserver(
      self, selector: #selector(showOnboarding),
      name: Notification.Name(LensOnboardingWindowController.showNotificationName), object: nil)
    turnOnLaunchAtLoginForNewInstalls()
    notificationCenter.addObserver(
      self, selector: #selector(updateStatusItemImage), name: LensUpdater.changedNotification, object: nil)
    // Only if the person has said yes; see LensUpdater.
    LensUpdater.shared.checkAtStartupIfAllowed()
    // The first-run tour asks for Accessibility access itself; after that, the plain dialog does.
    if LensOnboardingWindowController.isCompleted {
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
    let controller = onboardingWindowController ?? LensOnboardingWindowController()
    if onboardingWindowController == nil {
      controller.delegate = self
      onboardingWindowController = controller
    }
    controller.show()
  }

  /// Registers the stored shortcuts, or the defaults when none are stored.
  private func manageShortcuts() {
    let action: LensShortcutAction = { [weak self] shortcut in
      guard let self = self else {
        return
      }
      self.moveFrontmostWindow(action: shortcut.windowAction, keyCode: shortcut.shortcutKeyCode)
      self.updateCenterBandSessionKeys(modifiers: shortcut.shortcutModifiers)
      // Lets the first-run tour see the shortcut even when the hot key took the key press first.
      NotificationCenter.default.post(
        name: Notification.Name(LensOnboardingWindowController.shortcutPerformedNotificationName),
        object: self,
        userInfo: [LensOnboardingWindowController.shortcutNameUserInfoKey: shortcut.shortcutName ?? ""])
    }
    let shortcuts = LensDefaultShortcuts.replacingRetiredDefaults(
      shortcutStorage.loadShortcuts(action: action) ?? [], action: action)
    shortcutManager.manageShortcuts(LensDefaultShortcuts.fillingInMissing(shortcuts, action: action))
    shortcutManager.sessionKeyPressed = { [weak self] keyCode in
      guard let self = self else {
        return
      }
      guard let centerBand = self.windowPositionManager.activeCenterBandAction else {
        self.shortcutManager.endSessionKeys()
        return
      }
      self.moveFrontmostWindow(action: centerBand, keyCode: keyCode)
      if self.windowPositionManager.activeCenterBandAction == nil {
        self.shortcutManager.endSessionKeys()
      }
    }
    windowPositionManager.resizeSessionDidEnd = { [weak self] in
      self?.shortcutManager.endSessionKeys()
    }
  }

  /// Holds the arrow keys for a Center Top or Center Bottom session that a shortcut just started,
  /// or gives them back once no such session runs.
  private func updateCenterBandSessionKeys(modifiers: UInt) {
    if windowPositionManager.activeCenterBandAction != nil {
      shortcutManager.beginSessionKeys(modifiers: modifiers)
    } else {
      shortcutManager.endSessionKeys()
    }
  }

  /// Runs a shortcut's action: a Lens command, or a layout for the frontmost window. `keyCode` is
  /// the shortcut's key, or -1 when the action doesn't come from a key press.
  private func moveFrontmostWindow(action: String, keyCode: Int = -1) {
    if action.hasPrefix(LensCommand.prefix) {
      if let command = LensCommand(rawValue: action) {
        perform(command)
      }
      return
    }
    windowPositionManager.moveFrontmostWindowElement(
      LensAccessibilityElement.frontmostWindowElement(), action: action, keyCode: keyCode)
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
        let panel = statusPanel ?? LensStatusPanel()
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
      LensSnapHUD.shared.showMessage(
        "\(name) saved", detail: count == 1 ? "1 window" : "\(count) windows")
      return
    }
    guard let moved = workspaces.restore(slot: slot) else {
      NSSound.beep()
      LensSnapHUD.shared.showMessage("\(name) is empty", detail: "Save it first from the panel or Settings")
      return
    }
    LensSnapHUD.shared.showMessage(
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
    if LensAccessibilityPermission.isGranted {
      return
    }
    // An ordinary window, not an app-modal one, so the menu bar item and settings keep working;
    // it closes itself as soon as access is granted.
    let dialog = accessibilityDialog ?? LensAccessibilityDialog()
    dialog.openSettings = { [weak self] in self?.openSystemPreferences(nil) }
    accessibilityDialog = dialog
    dialog.showIfNeeded()
  }

  // MARK: - Launch at login

  /// Set once Lens has decided whether to turn on launch at login by default.
  static let launchAtLoginDefaultAppliedKey = "LensLaunchAtLoginDefaultApplied"

  /// Turns on "Launch Lens at login" the first time a new install starts. People who already use
  /// Lens (the welcome tour is done) keep whatever they chose, and turning it off later sticks.
  private func turnOnLaunchAtLoginForNewInstalls() {
    let userDefaults = UserDefaults.standard
    guard !userDefaults.bool(forKey: Self.launchAtLoginDefaultAppliedKey) else {
      return
    }
    userDefaults.set(true, forKey: Self.launchAtLoginDefaultAppliedKey)
    if !LensOnboardingWindowController.isCompleted && !LensLoginItemHelper.isLoginItemEnabled(for: .main) {
      LensLoginItemHelper.enableLoginItem(for: .main)
    }
  }

  // MARK: - Status item

  /// Adds the Appearance submenu and the "Show Snap HUD" toggle just above Preferences.
  private func addDisplaySettingsMenuItems() {
    let menu = LensDisplaySettingsMenu()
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
    // Any click opens the layout panel, which holds everything the old status menu did.
    item.button?.target = self
    item.button?.action = #selector(statusItemClicked(_:))
    item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    statusItem = item
    updateStatusItemImage()
    if statusPanel == nil {
      let panel = LensStatusPanel()
      panel.delegate = self
      statusPanel = panel
    }
  }

  /// The menu bar icon, with a dot when a newer version is waiting.
  @objc private func updateStatusItemImage() {
    guard let button = statusItem?.button else {
      return
    }
    guard let base = Bundle.main.image(forResource: "Lens Status Item") else {
      return
    }
    base.isTemplate = true
    let version = LensUpdater.shared.availableRelease?.version
    if version == nil {
      button.image = base
      button.toolTip = "Lens " + LensUtilities.applicationVersion
      return
    }
    let size = base.size
    let badged = NSImage(size: size, flipped: false) { rect in
      base.draw(in: rect)
      let diameter = max(4, (size.height * 0.32).rounded())
      let dot = NSRect(x: rect.maxX - diameter, y: rect.maxY - diameter, width: diameter, height: diameter)
      // Clear a ring around the dot so it reads against the icon, then draw the dot.
      NSGraphicsContext.current?.compositingOperation = .clear
      NSBezierPath(ovalIn: dot.insetBy(dx: -1.5, dy: -1.5)).fill()
      NSGraphicsContext.current?.compositingOperation = .sourceOver
      NSColor.black.setFill()
      NSBezierPath(ovalIn: dot).fill()
      return true
    }
    badged.isTemplate = true
    button.image = badged
    button.toolTip = "Lens \(LensUtilities.applicationVersion). Version \(version ?? "") is available."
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
        menuItem.keyEquivalent = LensShortcutTranslations.translateKeyCode(shortcut.shortcutKeyCode).lowercased()
        menuItem.keyEquivalentModifierMask = NSEvent.ModifierFlags(
          rawValue: LensShortcutTranslations.convertModifiersToCocoaIfNecessary(shortcut.shortcutModifiers))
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
    return blacklistedApplications.contains(bundleIdentifier)
  }

  private func enableShortcutsIfPermitted() {
    // Keep them off while a blacklisted app (such as Lens itself) is frontmost.
    if shortcutsAreOff(in: NSWorkspace.shared.frontmostApplication?.bundleIdentifier) {
      return
    }
    shortcutManager.registerShortcuts()
    NotificationCenter.default.post(name: Self.shortcutChangedNotification, object: self)
  }

  private func disableShortcutsIfFrontmostApplicationIsBlacklisted() {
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
  }
}

// MARK: - LensOnboardingDelegate

extension LensAppDelegate: LensOnboardingDelegate {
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
        rawValue: LensShortcutTranslations.convertModifiersToCocoaIfNecessary(shortcut.shortcutModifiers))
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

// MARK: - LensStatusPanelDelegate

extension LensAppDelegate: LensStatusPanelDelegate {
  func statusPanelPerformAction(_ actionName: String) {
    moveFrontmostWindow(action: actionName)
  }

  func statusPanelPerformAction(_ actionName: String, fractionNumerator: Double, fractionDenominator: Double) {
    windowPositionManager.moveFrontmostWindowElement(
      LensAccessibilityElement.frontmostWindowElement(), action: actionName,
      fractionNumerator: fractionNumerator, fractionDenominator: fractionDenominator)
  }

  func statusPanelUndo() {
    windowPositionManager.undoLastWindowAction()
  }

  func statusPanelShowShortcuts() {
    NSApp.activate(ignoringOtherApps: true)
    preferencesController.showWindow(tab: .layouts)
  }

  func statusPanelShowSettings() {
    NSApp.activate(ignoringOtherApps: true)
    preferencesController.showWindow(tab: .general)
  }

  func statusPanelRedo() {
    windowPositionManager.redoLastWindowAction()
  }

  func statusPanelFrontmostWindowRect() -> CGRect {
    guard let element = LensAccessibilityElement.frontmostWindowElement(), !element.isSheet(),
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
